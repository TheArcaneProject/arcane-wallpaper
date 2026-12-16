# Clean VM acceptance — manual configuration

A first-run user may skip the optional wizard, add a source and create a single-monitor set. Play Set offers connected local displays that can be safely remembered; the explicit Remember and Play action creates the registration and starts the chosen set. Ambiguous identities must be reviewed in Displays rather than silently rebound. When no usable destination exists, the dialog explains how to proceed.

The setup invitation is dismissed independently of wizard completion, either explicitly or after a remembered local display has usable playback and a current image. The permanent Setup Wizard button remains available. The dismissal is stored in the catalogue.

Library selection is temporary workspace state. Navigation and cancelled set creation preserve it; successful new set creation or closing the workspace clears it. Cancelling the shared Library picker on close also exits picker mode, without discarding the collection draft.

## Desktop checks
- On a fresh VM without the wizard, add a source, create a set, choose Remember and Play. Confirm registration persists when resizing the virtual monitor.
- Check the invitation disappears when a wallpaper starts; reopen the workspace and restart Plasma. Independently test dismissal on a clean snapshot.
- Select wallpapers and navigate between tabs. Cancel a new set and confirm selection remains. Save a new set and confirm selection clears. Close/reopen the workspace with a selection and confirm it clears.
- Run the wizard independently from a clean VM snapshot; it remains optional.

## Follow-up polish
A fresh Sources workspace with no folders offers Add Source Folder, not an unsaved-changes warning. Legacy nonempty sources may still be adopted explicitly without any edits; the adoption action and genuine draft changes are separate states. Removing all previously saved folders still requires applying changes and does not delete original images.
