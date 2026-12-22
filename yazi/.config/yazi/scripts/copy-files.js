// Put files on the macOS clipboard, so they can be pasted into Finder, Mail, etc.
// Usage: osascript -l JavaScript copy-files.js FILE...
ObjC.import("AppKit")

function run(argv) {
	const pb = $.NSPasteboard.generalPasteboard
	pb.clearContents
	const urls = $.NSMutableArray.alloc.init
	argv.forEach(p => urls.addObject($.NSURL.fileURLWithPath(p)))
	if (!pb.writeObjects(urls)) throw new Error("could not write to the clipboard")
}
