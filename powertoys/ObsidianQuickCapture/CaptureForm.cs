using System.ComponentModel;
using System.Diagnostics;
using System.Text.Json;
using Microsoft.CommandPalette.Extensions;
using Microsoft.CommandPalette.Extensions.Toolkit;

namespace ObsidianQuickCapture;

public sealed partial class CaptureForm : FormContent, IFormContent
{
    public CaptureForm()
    {
        TemplateJson = """
            {
              "type": "AdaptiveCard",
              "version": "1.5",
              "body": [
                {
                  "type": "Input.Text",
                  "id": "note",
                  "label": "Note for the Notes vault",
                  "placeholder": "Write something…",
                  "isMultiline": true,
                  "isRequired": true,
                  "errorMessage": "Enter a note before saving."
                }
              ],
              "actions": [{ "type": "Action.Submit", "title": "Save to Obsidian" }]
            }
            """;
        DataJson = "{}";
    }

    public override ICommandResult SubmitForm(string inputs)
    {
        try
        {
            using var form = JsonDocument.Parse(inputs);
            var note = form.RootElement.TryGetProperty("note", out var value) && value.ValueKind == JsonValueKind.String
                ? value.GetString()
                : null;
            if (string.IsNullOrWhiteSpace(note))
                return ShowError("Enter a note before saving.");

            var cli = FindObsidian();
            if (cli is null)
                return ShowError("Obsidian.com not found. Enable the CLI in Obsidian and add it to PATH.");

            var start = new ProcessStartInfo(cli) { UseShellExecute = false, CreateNoWindow = true };
            start.ArgumentList.Add("vault=Notes");
            start.ArgumentList.Add("unique");
            // Obsidian's CLI uses literal \n for line breaks in content arguments.
            start.ArgumentList.Add("content=" + note.ReplaceLineEndings("\\n"));
            using var process = Process.Start(start);
            if (process is null)
                return ShowError("Could not start the Obsidian CLI.");
            if (!process.WaitForExit(20_000))
                return ShowError("Obsidian did not respond. Check the vault before retrying.");
            if (process.ExitCode != 0)
                return ShowError($"Obsidian could not save the note (exit code {process.ExitCode}).");

            return CommandResult.Dismiss();
        }
        catch (Exception ex) when (ex is JsonException or InvalidOperationException or Win32Exception)
        {
            return ShowError("Could not save the note. Check that Obsidian's CLI is enabled.");
        }
    }

    private static ICommandResult ShowError(string message)
    {
        new ToastStatusMessage(message).Show();
        return CommandResult.KeepOpen();
    }

    private static string? FindObsidian()
    {
        var local = Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData);
        var standard = Path.Combine(local, "Programs", "Obsidian", "Obsidian.com");
        if (File.Exists(standard))
            return standard;

        foreach (var directory in (Environment.GetEnvironmentVariable("PATH") ?? "").Split(';', StringSplitOptions.RemoveEmptyEntries))
        {
            var path = directory.Trim().Trim('"');
            if (!Path.IsPathFullyQualified(path))
                continue;
            var candidate = Path.Combine(path, "Obsidian.com");
            if (File.Exists(candidate))
                return candidate;
        }

        return null;
    }
}
