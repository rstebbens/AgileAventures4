# Editing the Chrome Plated monitor

Open `scenes/ui/DeliveryDashboard.tscn` in Godot's 2D editor.

- Select `Surface` to change the page background colour.
- Edit `DeliveryDashboardTheme.tres` to change label colours, button states and tab styles. This theme belongs to the monitor; dialogue styling is independent.
- Select the scene root to set the body, secondary and heading font sizes, tab height and action height in the Inspector. These are display-pixel targets; the controller scales them for the viewport.
- Edit the `Heading` and `Address` labels directly. The address is decorative browser styling, not an embedded web browser.
- Edit either tab's containers and labels to change its layout. Native containers handle wrapping and scrolling; the actions remain outside the scrolling content.
- Select `Pretty Graph/Details/Chart` to edit the graph colours. Match the three legend label colours when changing the corresponding traces.

The order, strategy, outcomes and production figures are populated from game state. The scene's initial order/strategy text is an editor preview. Existing advance permissions, production calculations and signals remain in their current controllers.

Check both tabs in mobile portrait, mobile landscape and desktop layouts after changing sizes. The regression suite checks readable tab sizing, touch targets, light-theme contrast and action visibility alongside the existing production behaviour.
