#!/usr/bin/env perl
# Normalize the Electron main process menu so macOS registers the system
# key equivalents (Cmd+Q / Cmd+W) reliably.
#
#  1) Remove `win.removeMenu();`. On macOS this strips the native menu bar,
#     which is what owns the Command+Q / Command+W accelerators. With the
#     menu bar gone, Cmd+Q and Cmd+W die while the red close button (a
#     title-bar control, not a menu accelerator) keeps working -- exactly
#     the symptom reported.
#
#  2) Replace the explicit `Command+Q` Quit item with the native
#     `role: 'quit'` (the system/Apple implementation) so the accelerator is
#     registered by the OS menu itself and stays in sync with the app name.
use strict;
use warnings;

my $file = shift or die "usage: $0 <main.js>\n";
open my $fh, '<', $file or die "cannot open $file: $!\n";
local $/;
my $src = <$fh>;
close $fh;

# 1) Drop whole-line `win.removeMenu();` calls.
$src =~ s/^[ \t]*win\.removeMenu\(\);[ \t]*\r?\n//mg;

# 2) Swap the explicit Command+Q Quit item for the native quit role.
#    Tolerates single- and multi-line object layouts.
$src =~ s/\{\s*label:\s*['"]Quit['"]\s*,\s*accelerator:\s*['"]Command\+Q['"]\s*,\s*click:\s*\(\s*\)\s*=>\s*app\.quit\(\s*\)\s*\}/\{ role: 'quit' \}/gs;

# 3) Make the main process the single authority for closing.
#    GeoGebra's renderer installs a `beforeunload` handler that returns a
#    non-void value, which -- per Electron -- SILENTLY cancels the close (no
#    prompt). That makes Cmd+Q / Cmd+W appear dead while Cmd+C/X/V/M (and the
#    red close button) still work. `will-prevent-unload` is Electron's official
#    hook for this: we override the page's objection when the main process has
#    already determined there are no unsaved changes (the close handler shows
#    the save dialog otherwise), so the window closes and the app can quit.
my $close_override_marker = 'GGB-CLOSE-OVERRIDE';
if (index($src, $close_override_marker) < 0) {
    my $inject = "\n    // $close_override_marker\n"
        . "    win.webContents.on('will-prevent-unload', (event) => {\n"
        . "        if (!win.unsaved || !win.unsaved[0]) {\n"
        . "            event.preventDefault();\n"
        . "        }\n"
        . "    });";
    $src =~ s/(win\.loadURL\(startUrl\);)/$1$inject/;
}

open my $out, '>', $file or die "cannot write $file: $!\n";
print $out $src;
close $out;

print "normalized menu: $file\n";
