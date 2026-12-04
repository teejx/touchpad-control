local function render()
    panel.render(ui.column({ gap = 16 }, {
        ui.label({
            text = "Touchpad Control",
            fontSize = 20,
            fontWeight = "bold",
            color = "primary",
        }),
        ui.label({ text = "Hyprland scroll sensitivity" }),
        ui.label({ text = "Plugin foundation loaded successfully." }),
        ui.button({ text = "Close", onClick = "closePanel" }),
    }))
end

function onOpen(context)
    render()
end

function closePanel()
    panel.close()
end
