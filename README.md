# dotfiles

Managed with [`dotter`](https://github.com/SuperCuber/dotter/wiki/1.-Getting-Started).
The linux and windows binaries are hosted in repo.

## Setup

Create `.dotter/local.toml` and specify which packages you want.

```toml
packages = ["default", "nu", "zed", "nvim"]
```

## Windows: PowerToys

On Windows, add `includes = [".dotter/windows.toml"]` to your Dotter local config (already set in `.dotter/Hybl20007.toml`). The `default` package pulls in `powertoys`, which deploys `default.json` to `%LOCALAPPDATA%\Microsoft\PowerToys\Keyboard Manager`.

If Dotter skips an existing profile, quit PowerToys and move `default.json` somewhere safe before redeploying. Then start PowerToys, enable Keyboard Manager, and select the `default` profile if another profile is active.

### Install Obsidian Quick Capture

Enable Command Palette in PowerToys and the CLI in Obsidian. For this local install, enable Windows Developer Mode and use the .NET 10 SDK. From PowerShell in the repo root:

```powershell
$install = Join-Path $env:LOCALAPPDATA 'Dotfiles\ObsidianQuickCapture'
# Stop both processes before updating the registration to avoid stale commands.
Get-Process Microsoft.CmdPal.UI, ObsidianQuickCapture -ErrorAction SilentlyContinue | Stop-Process
dotnet publish .\powertoys\ObsidianQuickCapture -c Release -r win-x64 --self-contained -o $install
if ($LASTEXITCODE -eq 0) {
    Add-AppxPackage -Register (Join-Path $install 'AppxManifest.xml') -ErrorAction Stop
    Start-Process 'x-cmdpal://'
}
```

Use `win-arm64` instead on ARM64. Dotter does not register the extension. Open Command Palette and search for **Obsidian Quick Capture**. Write a multiline note and select **Save to Obsidian** to create a note in the `Notes` vault. From the note field, use **Tab**, then **Enter**, to save without the mouse. Command Palette does not expose a **Ctrl+Enter** submit shortcut for multiline extension forms.

To open the capture form from anywhere, highlight **Obsidian Quick Capture** in Command Palette, open **More** (**Ctrl+K**), and choose **Assign shortcut**. Set it to **Win+Shift+O**. If you have the old Keyboard Manager remap for **Ctrl+Alt+N**, remove it or redeploy the current profile first.

The extension uses the official [Obsidian gradient logo](https://obsidian.md/images/obsidian-logo-gradient.svg) for personal use; see the [Obsidian brand guidelines](https://obsidian.md/brand).
