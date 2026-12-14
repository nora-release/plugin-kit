CREATE TABLE "com_nora_example_todo__items" (
	"id" INTEGER PRIMARY KEY AUTOINCREMENT,
	"title" TEXT NOT NULL,
	"done" INTEGER NOT NULL DEFAULT 0,
	"created_at" TEXT NOT NULL
);
