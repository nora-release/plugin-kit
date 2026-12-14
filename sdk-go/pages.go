package noraplugin

import "context"

// PagesService is the host service a process tells its own pages through.
const PagesService = "nora.pages"

// PagesChanged tells the plugin's pages that what they show has changed,
// naming a topic or none, so a page that is shown reads the process again.
// The plugin must inject PagesService.
func PagesChanged(ctx context.Context, topic string) error {
	_, err := CallService(ctx, PagesService, "changed", map[string]string{"topic": topic})
	return err
}
