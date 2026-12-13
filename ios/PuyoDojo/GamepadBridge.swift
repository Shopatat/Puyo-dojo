import Foundation
import GameController
import WebKit

/// Lit les manettes avec le framework GameController d'iOS (fiable, contrairement à la
/// Gamepad API de WKWebView) et les présente à la page comme des manettes « standard » :
/// navigator.getGamepads() renvoie ces manettes, et gamepadconnected / gamepaddisconnected
/// sont envoyés. Le code du Dojo n'a donc rien à changer.
final class GamepadBridge {
    private weak var webView: WKWebView?
    private var slots: [GCController?] = [nil, nil, nil, nil]
    private var dirty = Set<Int>()
    private var flushScheduled = false

    init(webView: WKWebView) {
        self.webView = webView
        let nc = NotificationCenter.default
        nc.addObserver(forName: .GCControllerDidConnect, object: nil, queue: .main) { [weak self] n in
            if let c = n.object as? GCController { self?.attach(c) }
        }
        nc.addObserver(forName: .GCControllerDidDisconnect, object: nil, queue: .main) { [weak self] n in
            if let c = n.object as? GCController { self?.detach(c) }
        }
        GCController.controllers().forEach { attach($0) }
    }

    /// Après chargement de la page : on (re)déclare toutes les manettes déjà branchées.
    func announceAll() {
        for (i, c) in slots.enumerated() {
            guard let c = c else { continue }
            js("window.__nativePad&&__nativePad.connect(\(i),\(Self.quote(Self.name(of: c))))")
            push(i)
        }
    }

    private func attach(_ c: GCController) {
        guard c.extendedGamepad != nil, !slots.contains(where: { $0 === c }),
              let i = slots.firstIndex(where: { $0 == nil }) else { return }
        slots[i] = c
        c.extendedGamepad?.valueChangedHandler = { [weak self] _, _ in self?.markDirty(i) }
        js("window.__nativePad&&__nativePad.connect(\(i),\(Self.quote(Self.name(of: c))))")
        push(i)
    }

    private func detach(_ c: GCController) {
        guard let i = slots.firstIndex(where: { $0 === c }) else { return }
        slots[i] = nil
        c.extendedGamepad?.valueChangedHandler = nil
        js("window.__nativePad&&__nativePad.disconnect(\(i))")
    }

    private func markDirty(_ i: Int) {
        dirty.insert(i)
        guard !flushScheduled else { return }
        flushScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            self.flushScheduled = false
            let todo = self.dirty
            self.dirty.removeAll()
            todo.forEach { self.push($0) }
        }
    }

    /// Ordre « standard » du W3C : 0 bas, 1 droite, 2 gauche, 3 haut, 4 L1, 5 R1, 6 L2, 7 R2,
    /// 8 Share/Select, 9 Options/Start, 10 L3, 11 R3, 12-15 croix (haut, bas, gauche, droite),
    /// 16 Home/PS, 17 pavé tactile.
    private func push(_ i: Int) {
        guard i < slots.count, let c = slots[i], let g = c.extendedGamepad else { return }
        let list: [GCControllerButtonInput?] = [
            g.buttonA, g.buttonB, g.buttonX, g.buttonY,
            g.leftShoulder, g.rightShoulder, g.leftTrigger, g.rightTrigger,
            g.buttonOptions, g.buttonMenu, g.leftThumbstickButton, g.rightThumbstickButton,
            g.dpad.up, g.dpad.down, g.dpad.left, g.dpad.right,
            g.buttonHome, (g as? GCDualShockGamepad)?.touchpadButton ?? (g as? GCDualSenseGamepad)?.touchpadButton
        ]
        let values = list.map { b -> String in
            guard let b = b else { return "0" }
            return b.isPressed ? Self.num(max(b.value, 0.51)) : Self.num(min(b.value, 0.49))
        }
        let axes = [g.leftThumbstick.xAxis.value, -g.leftThumbstick.yAxis.value,
                    g.rightThumbstick.xAxis.value, -g.rightThumbstick.yAxis.value].map(Self.num)
        js("window.__nativePad&&__nativePad.update(\(i),[\(values.joined(separator: ","))],[\(axes.joined(separator: ","))])")
    }

    private func js(_ code: String) {
        webView?.evaluateJavaScript(code, completionHandler: nil)
    }

    private static func num(_ v: Float) -> String { String(format: "%.3f", Double(v)) }

    private static func name(of c: GCController) -> String {
        var n = c.vendorName ?? "Manette"
        if c.extendedGamepad is GCDualShockGamepad, !n.lowercased().contains("dualshock") { n += " (DualShock)" }
        if c.extendedGamepad is GCDualSenseGamepad, !n.lowercased().contains("dualsense") { n += " (DualSense)" }
        if c.extendedGamepad is GCXboxGamepad, !n.lowercased().contains("xbox") { n += " (Xbox)" }
        return n + " (natif iOS)"
    }

    private static func quote(_ s: String) -> String {
        let data = try? JSONSerialization.data(withJSONObject: [s])
        let arr = data.flatMap { String(data: $0, encoding: .utf8) } ?? "[\"Manette\"]"
        return String(arr.dropFirst().dropLast())
    }

    /// Script injecté au tout début de la page.
    static let pageScript = """
    (function () {
      var pads = [null, null, null, null];
      function make(i, id) {
        var b = []; for (var k = 0; k < 18; k++) b.push({ pressed: false, touched: false, value: 0 });
        return { id: id, index: i, connected: true, mapping: 'standard', timestamp: performance.now(),
                 buttons: b, axes: [0, 0, 0, 0], vibrationActuator: null };
      }
      function fire(type, g) {
        var e = new Event(type); Object.defineProperty(e, 'gamepad', { value: g }); window.dispatchEvent(e);
      }
      window.__nativePad = {
        connect: function (i, id) {
          if (pads[i] && pads[i].id === id) return;
          pads[i] = make(i, id); fire('gamepadconnected', pads[i]);
        },
        disconnect: function (i) {
          var g = pads[i]; if (!g) return; g.connected = false; pads[i] = null; fire('gamepaddisconnected', g);
        },
        update: function (i, v, a) {
          var g = pads[i]; if (!g) return;
          for (var k = 0; k < v.length && k < g.buttons.length; k++) {
            var x = v[k]; g.buttons[k].value = x; g.buttons[k].pressed = x > 0.5; g.buttons[k].touched = x > 0;
          }
          g.axes = a; g.timestamp = performance.now();
        }
      };
      try {
        Object.defineProperty(navigator, 'getGamepads', { configurable: true, value: function () { return pads.slice(); } });
      } catch (e) {}
      window.__nativeApp = true;
    })();
    """
}
