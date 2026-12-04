
function update()
    barWidget.render(ui.column({
        width = 20,
        height = 16,
        border = "primary",
        borderWidth = 1.5,
        radius = 3,
        gap = 0,
        clip = true,
    }, {
        ui.spacer({
            flexGrow = 1,
        }),
        ui.box({
            height = 1.5,
            width = 20,
            fill = "primary",
        }),
        ui.row({
            height = 4,
            gap = 0,
        }, {
            ui.spacer({ flexGrow = 1 }),
            ui.box({
                width = 1.5,
                height = 4,
                fill = "primary",
            }),
            ui.spacer({ flexGrow = 1 }),
        }),
    }))

    barWidget.setTooltip("Touchpad Control")
    noctalia.setUpdateInterval(0)
end

function onClick()
    noctalia.togglePanel("teejx/touchpad-control:panel")
end

