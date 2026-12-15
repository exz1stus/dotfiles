-- Catppuccin Mocha  https://catppuccin.com/palette
C = {
    base     = "rgb(1e1e2e)", mantle  = "rgb(181825)", crust  = "rgb(11111b)",
    surface0 = "rgb(313244)", surface1 = "rgb(45475a)", overlay0 = "rgb(6c7086)",
    text     = "rgb(cdd6f4)",
    lavender = "rgb(b4befe)", blue = "rgb(89b4fa)", sapphire = "rgb(74c7ec)",
    teal     = "rgb(94e2d5)", green = "rgb(a6e3a1)", yellow = "rgb(f9e2af)",
    peach    = "rgb(fab387)", red = "rgb(f38ba8)", mauve = "rgb(cba6f7)",
    pink     = "rgb(f5c2e7)",
}

-- Default apps
TERMINAL     = "kitty"
FILE_MANAGER = "dolphin"
BROWSER      = "google-chrome-stable"
LAUNCHER     = "rofi -show drun"
-- Every GUI app is started through uwsm so it lands in its own systemd scope
APP          = "uwsm app -- "
BIN          = os.getenv("HOME") .. "/.local/bin/"
