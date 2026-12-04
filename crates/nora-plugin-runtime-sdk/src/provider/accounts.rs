use crate::protocol::RpcError;
use crate::PluginContext;
use serde::{Deserialize, Serialize};
use serde_json::{json, Value};

/// The host service a provider plugin keeps its accounts in: Nora saves
/// them in its own database, one row per account, and the plugin reads and
/// writes them through [`Accounts`].
pub const ACCOUNTS_SERVICE: &str = "ai.provider.accounts";

/// An account to save: how it shows and what signs its requests.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Account {
    /// How the account shows, an email usually; unique per provider, so
    /// saving one by a name already saved replaces that account.
    pub name: String,
    pub credentials: Value,
    /// When the credentials expire (RFC 3339): the host asks
    /// `provider/refresh` shortly before.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub expires_at: Option<String>,
}

/// An account as the host keeps it.
#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SavedAccount {
    pub id: String,
    pub name: String,
    pub credentials: Value,
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub expires_at: Option<String>,
}

/// One provider's accounts in the host's database. Every call goes to the
/// host during the question being answered; the host lets a plugin reach
/// only the accounts of the providers it declares.
#[derive(Clone)]
pub struct Accounts {
    context: PluginContext,
    provider: String,
}

impl std::fmt::Debug for Accounts {
    fn fmt(&self, formatter: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        formatter
            .debug_struct("Accounts")
            .field("provider", &self.provider)
            .finish_non_exhaustive()
    }
}

impl Accounts {
    pub(crate) fn new(context: PluginContext, provider: String) -> Self {
        Self { context, provider }
    }

    /// The provider's accounts, in the order they were first saved.
    pub async fn list(&self) -> Result<Vec<SavedAccount>, RpcError> {
        let listed = self.call("accounts/list", json!({})).await?;
        serde_json::from_value(listed).map_err(unreadable)
    }

    /// Saves a signed-in account, replacing the one of the same name, and
    /// answers its id.
    pub async fn save(&self, account: Account) -> Result<String, RpcError> {
        let saved = self
            .call(
                "accounts/save",
                serde_json::to_value(account).map_err(unreadable)?,
            )
            .await?;
        saved["id"]
            .as_str()
            .map(str::to_owned)
            .ok_or_else(|| unreadable("the host answered no id"))
    }

    /// Replaces the credentials of the account `id`, renewed or rotated.
    pub async fn update(
        &self,
        id: &str,
        credentials: Value,
        expires_at: Option<String>,
    ) -> Result<(), RpcError> {
        self.call(
            "accounts/update",
            json!({"id": id, "credentials": credentials, "expiresAt": expires_at}),
        )
        .await
        .map(drop)
    }

    /// Forgets the account `id`.
    pub async fn remove(&self, id: &str) -> Result<(), RpcError> {
        self.call("accounts/remove", json!({"id": id}))
            .await
            .map(drop)
    }

    async fn call(&self, method: &str, mut arguments: Value) -> Result<Value, RpcError> {
        arguments["provider"] = Value::String(self.provider.clone());
        self.context
            .call_service(ACCOUNTS_SERVICE, method, arguments)
            .await
    }
}

fn unreadable(error: impl std::fmt::Display) -> RpcError {
    RpcError::new(-32603, format!("Unreadable account: {error}"))
}
