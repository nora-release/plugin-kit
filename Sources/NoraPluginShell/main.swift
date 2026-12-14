import AppKit

// The application a .na plugin's pages come in: macOS finds an ExtensionKit
// extension only inside an application. Nora starts it once with
// --nora-register so macOS registers the extension; it shows nothing and quits.
let application = NSApplication.shared
application.setActivationPolicy(.prohibited)
DispatchQueue.main.async { application.terminate(nil) }
application.run()
