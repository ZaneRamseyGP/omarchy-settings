import QtQuick

// Match the shell's touchpad multiplier. Keep fractional wheel ticks and
// update immediately so a second event never waits for a flick to finish.
WheelHandler {
    required property Flickable flickable
    parent: flickable
    target: null
    enabled: flickable.interactive
    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    onWheel: event => {
        const delta = event.pixelDelta.y * 3 || event.angleDelta.y / 120 * Math.min(144, flickable.height * 0.7)
        const end = flickable.originY + Math.max(0, flickable.contentHeight - flickable.height)
        const next = Math.max(flickable.originY, Math.min(end, flickable.contentY - delta))
        event.accepted = delta !== 0 && next !== flickable.contentY
        if (event.accepted) {
            flickable.cancelFlick()
            flickable.contentY = next
        }
    }
}
