using System.Runtime.InteropServices;
using Microsoft.CommandPalette.Extensions;
using Microsoft.CommandPalette.Extensions.Toolkit;
using Shmuelie.WinRTServer;
using Shmuelie.WinRTServer.CsWinRT;
using Windows.Storage;
using Windows.Storage.Streams;

namespace ObsidianQuickCapture;

internal static class Program
{
    [MTAThread]
    public static void Main(string[] args)
    {
        if (args is not ["-RegisterProcessAsComServer", ..])
            return;

        using var shutdown = new ManualResetEvent(false);
        var extension = new CaptureExtension(shutdown);
        var server = new ComServer();
        server.RegisterClass<CaptureExtension, IExtension>(() => extension);
        server.Start();
        shutdown.WaitOne();
        server.Stop();
        server.UnsafeDispose();
    }
}

[Guid("c9385bdc-7b58-490d-8940-f2efa2fee0f0")]
public sealed partial class CaptureExtension(ManualResetEvent shutdown) : IExtension, IDisposable
{
    private readonly CaptureProvider _provider = new();

    public object? GetProvider(ProviderType providerType) =>
        providerType == ProviderType.Commands ? _provider : null;

    public void Dispose() => shutdown.Set();
}

internal sealed partial class CaptureProvider : CommandProvider
{
    private readonly CapturePage _page = new();
    private readonly CommandItem _item;

    public CaptureProvider()
    {
        Id = "dotfiles.obsidian";
        DisplayName = "Obsidian Quick Capture";
        var iconPath = Path.Combine(AppContext.BaseDirectory, "Assets", "Square150x150Logo.png");
        // Give the palette a WinRT stream reference, not a local icon-path string.
        var iconFile = StorageFile.GetFileFromPathAsync(iconPath).AsTask().GetAwaiter().GetResult();
        Icon = new IconInfo(new IconData(RandomAccessStreamReference.CreateFromFile(iconFile)));
        _page.Icon = Icon;
        _item = new CommandItem(_page)
        {
            Title = DisplayName,
            Icon = Icon,
            Subtitle = "Create a note in the Notes vault",
        };
    }

    public override ICommandItem[] TopLevelCommands() => [_item];

    public override ICommand? GetCommand(string id) => id == _page.Id ? _page : null;

    public override ICommandItem? GetCommandItem(string id) => id == _page.Id ? _item : null;
}

public sealed partial class CapturePage : ContentPage, IContentPage
{
    public CapturePage()
    {
        Id = "quick-capture";
        Name = "Obsidian Quick Capture";
    }

    public override IContent[] GetContent() => [new CaptureForm()];
}
