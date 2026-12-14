// The Todo example's process: it keeps the list in Nora's database through
// nora.storage, offers the agent an add_todo tool, and answers its own pages
// through the service named after the plugin.
package main

import (
	"context"
	"encoding/json"
	"fmt"
	"os"
	"strings"
	"time"

	plugin "github.com/nora-release/plugin-kit/sdk-go"
)

const (
	pluginID = "com.nora.example.todo"
	table    = `"com_nora_example_todo__items"`
)

type item struct {
	ID    int64  `json:"id"`
	Title string `json:"title"`
	Done  bool   `json:"done"`
}

type statement struct {
	SQL    string `json:"sql"`
	Params []any  `json:"params,omitempty"`
}

type todo struct{}

func (todo) Initialize(context.Context, plugin.InitializeParams) (plugin.InitializeResult, error) {
	schema, err := os.ReadFile(schemaPath())
	if err != nil {
		return plugin.InitializeResult{}, err
	}
	return plugin.InitializeResult{
		ProtocolVersion: plugin.ProtocolVersion,
		Services:        []string{pluginID},
		Tools: []plugin.ToolDefinition{{
			Name: "add_todo", Description: "Add an item to the person's to-do list.", InputSchema: schema,
		}},
	}, nil
}

func (todo) CallTool(ctx context.Context, call plugin.CallToolParams) (plugin.ToolResult, error) {
	var arguments struct {
		Title string `json:"title"`
	}
	if err := json.Unmarshal(call.Arguments, &arguments); err != nil {
		return plugin.ToolResult{}, err
	}
	added, err := add(ctx, arguments.Title)
	if err != nil {
		return plugin.ToolResult{}, err
	}
	return plugin.Text(fmt.Sprintf("Added \"%s\" to the to-do list.", added.Title)), nil
}

// CallService answers the plugin's pages: list, add, toggle and remove.
func (todo) CallService(ctx context.Context, call plugin.ServiceCallParams) (json.RawMessage, error) {
	var arguments struct {
		ID    int64  `json:"id"`
		Title string `json:"title"`
	}
	if len(call.Arguments) > 0 {
		if err := json.Unmarshal(call.Arguments, &arguments); err != nil {
			return nil, err
		}
	}
	switch call.Method {
	case "list":
		items, err := list(ctx)
		if err != nil {
			return nil, err
		}
		return json.Marshal(map[string]any{"items": items})
	case "add":
		added, err := add(ctx, arguments.Title)
		if err != nil {
			return nil, err
		}
		return json.Marshal(added)
	case "toggle":
		return done(execute(ctx, statement{SQL: `UPDATE ` + table + ` SET "done" = 1 - "done" WHERE "id" = ?`, Params: []any{arguments.ID}}))
	case "remove":
		return done(execute(ctx, statement{SQL: `DELETE FROM ` + table + ` WHERE "id" = ?`, Params: []any{arguments.ID}}))
	case "clearDone":
		return done(execute(ctx, statement{SQL: `DELETE FROM ` + table + ` WHERE "done" = 1`}))
	}
	return nil, &plugin.RPCError{Code: -32601, Message: "Unknown method " + call.Method}
}

func list(ctx context.Context) ([]item, error) {
	answer, err := plugin.CallService(ctx, "nora.storage", "query",
		statement{SQL: `SELECT "id", "title", "done" FROM ` + table + ` ORDER BY "done", "id" DESC`})
	if err != nil {
		return nil, err
	}
	var result struct {
		Rows []struct {
			ID    int64  `json:"id"`
			Title string `json:"title"`
			Done  int64  `json:"done"`
		} `json:"rows"`
	}
	if err := json.Unmarshal(answer, &result); err != nil {
		return nil, err
	}
	items := make([]item, 0, len(result.Rows))
	for _, row := range result.Rows {
		items = append(items, item{ID: row.ID, Title: row.Title, Done: row.Done != 0})
	}
	return items, nil
}

func add(ctx context.Context, title string) (item, error) {
	title = strings.TrimSpace(title)
	if title == "" {
		return item{}, &plugin.RPCError{Code: -32602, Message: "A to-do needs a title"}
	}
	answer, err := execute(ctx, statement{
		SQL:    `INSERT INTO ` + table + ` ("title", "created_at") VALUES (?, ?) RETURNING "id"`,
		Params: []any{title, time.Now().UTC().Format(time.RFC3339)},
	})
	if err != nil {
		return item{}, err
	}
	var result struct {
		Results []struct {
			Rows []struct {
				ID int64 `json:"id"`
			} `json:"rows"`
		} `json:"results"`
	}
	if err := json.Unmarshal(answer, &result); err != nil || len(result.Results) == 0 || len(result.Results[0].Rows) == 0 {
		return item{}, fmt.Errorf("the new to-do was not saved")
	}
	return item{ID: result.Results[0].Rows[0].ID, Title: title}, nil
}

// execute writes the list, then tells the plugin's pages it changed, so a
// to-do the agent adds shows in the sidebar at once.
func execute(ctx context.Context, statements ...statement) (json.RawMessage, error) {
	answer, err := plugin.CallService(ctx, "nora.storage", "execute", map[string]any{"statements": statements})
	if err != nil {
		return nil, err
	}
	_ = plugin.PagesChanged(ctx, "items")
	return answer, nil
}

func done(_ json.RawMessage, err error) (json.RawMessage, error) {
	if err != nil {
		return nil, err
	}
	return json.RawMessage(`true`), nil
}

// schemaPath is the tool's schema in the package: the process runs from
// bin/, beside schemas/.
func schemaPath() string {
	executable, err := os.Executable()
	if err != nil {
		return "schemas/add_todo.json"
	}
	return strings.TrimSuffix(executable, "/bin/todo") + "/schemas/add_todo.json"
}

func main() {
	if err := plugin.Serve(context.Background(), todo{}); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
