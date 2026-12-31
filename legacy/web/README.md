# Browser inputs for offline export

The Apple app builds from ios. These 56 JavaScript modules and index.html previously occupied the repository root. The website remains on main. Never deploy this folder or merge the native branch to main. The remaining scripts under tools and ios/tools support offline generation and regression work. Shared textures, maps, source art, audio and credits keep their paths.

The exporter expects a browser page at the root beside the shared assets. To avoid placing web files back in the native working tree, run from the repository root after committing generator changes:

```sh
work=$(sh ios/tools/prepare-export.sh) && cd "$work"
```

This creates a new temporary directory from committed HEAD, overlays these source files there and prints the directory. Use the Making the data commands in [ios/README.md](../../ios/README.md) in that copy. The export copy has no .git metadata. Run history-based recording commands from the real checkout. Compare generated files and copy just the intended data back. Never commit a disposable checkout. No export or npm install is required for ordinary Xcode builds.
