# MystiaPadFix

[简体中文](README.zh-CN.md) | English

A small, unofficial macOS runtime patch for incorrect Xbox Bluetooth controller button mapping in **Touhou Mystia's Izakaya (东方夜雀食堂)**, Steam App ID `1584090`.

If your controller works correctly in Steam and browser controller tests, but the game treats Y as X, LB as Y, or the center buttons as shoulder buttons, this patch may help. It corrects the underlying Unity input layout rather than changing individual in-game bindings.

**Status: v0.1 — tested successfully on one real Mac, including launching directly from Steam.** This is not a universal Xbox controller driver.

## Compatibility

| Item | Tested environment |
| --- | --- |
| Game | Steam macOS build, Intel `x86_64` (running via Rosetta) |
| Engine | Unity 2021.3.28f1 |
| Input System | 1.3.0, as indicated by the game's metadata |
| Mac | Apple Silicon (M5), macOS 27.3 RC (tester-reported) |
| Controller | Flydigi Direwolf 4 / 冰原狼 4 (model not independently verified), Xbox Bluetooth mode |
| HID identity | `Xbox Wireless Controller`, VID `045e`, PID `02e0`, 16-byte input report |

Other game builds, genuine Xbox controllers, newer firmware, Switch Pro mode, wired controllers and other games are **not verified**. The current implementation applies an override to the entire matching Unity layout, not an individual VID/PID or report length. Do not use it with a controller that already works correctly; disconnect other gamepads when testing.

## Quick start

1. Quit the game. Leave Steam running and connect your controller in Xbox Bluetooth mode. Disable Steam Input for this game for the initial test.
2. Install Apple's Command Line Tools if needed (`xcode-select --install`; finish installation before proceeding).
3. Download `mystia-pad-fix.sh` from this repository. In Terminal, run:

   ```sh
   bash ~/Downloads/mystia-pad-fix.sh
   ```

   Adjust the script path if you downloaded it elsewhere. The script builds and ad-hoc signs an Intel dynamic library, then launches the game. It expects the default Steam installation location; for another Steam library, edit the `ROOT` variable in the script.
4. Enter the game and test buttons, sticks and triggers. The first patch attempt is scheduled after 10 seconds. The initial load message confirms library loading, not successful remapping. On the tested machine the buttons were fixed even though later patch logs were not visible.

The script creates `~/mystia-pad-fix/` with `fix.c`, `libMystiaPadFix.dylib` and a launch log. No `sudo`, SIP changes, game binary edits or game re-signing are requested. The generated library is local to your machine.

## Launch normally through Steam (recommended after testing)

After a successful test, quit the game. In Steam, right-click the game → **Properties → General → Launch Options**. Paste the following on one line, replacing `YOUR_MAC_USERNAME` with your actual macOS short username (or substitute the full absolute library path):

```sh
/bin/zsh -c "open --env DYLD_INSERT_LIBRARIES=/Users/YOUR_MAC_USERNAME/mystia-pad-fix/libMystiaPadFix.dylib:$STEAM_DYLD_INSERT_LIBRARIES -nW %command% --args"
```

To obtain the absolute library path, run `echo "$HOME/mystia-pad-fix/libMystiaPadFix.dylib"` in Terminal. The example assumes a username/path without spaces or shell metacharacters.

Click Play in Steam as usual. You do not need to rebuild each time. This exact launch approach worked on the tested system; other macOS or Steam versions may handle `open --env` and launch options differently. If it fails, clear the launch option and use the script instead. If you only want to build the library without launching the game, run:

```sh
bash ~/Downloads/mystia-pad-fix.sh --build-only
```

## What goes wrong?

The affected controller exposes an early Xbox-style Bluetooth HID report (16 bytes, including report ID). Its ten digital buttons occupy consecutive bits. Unity Input System 1.3.0 contains a wireless Xbox layout named `XboxOneGampadMacOSWireless` (spelling is intentional) with different bit assignments. Its product-name matcher can match `Xbox Wireless Controller` even when the report format differs.

The measured report, with zero-based offsets, is:

| Byte(s) | Meaning |
| --- | --- |
| 0 | Report ID `01` |
| 1–8 | Stick axes |
| 9–12 | Analog triggers |
| 13 | D-pad hat |
| 14–15 | Digital buttons |

| Physical button | Actual bit (starting at byte 14) | Unity 1.3.0 expected bit |
| --- | ---: | ---: |
| A | 0 | 0 |
| B | 1 | 1 |
| X | 2 | 3 |
| Y | 3 | 4 |
| LB | 4 | 6 |
| RB | 5 | 7 |
| View / Back | 6 | 16 |
| Menu / Start | 7 | 11 |
| L3 | 8 | 13 |
| R3 | 9 | 14 |

This explains observed Y → X, LB → Y, View → LB and Menu → RB behavior. Some other buttons may be ignored. The table describes the reference layout and measured report, not a claim that every incorrect binding was observed in the game.

## How the patch works

The shell script embeds the original v0.1 C source and compiles it with `clang -arch x86_64 -dynamiclib`. `DYLD_INSERT_LIBRARIES` loads the resulting library into the game process. It locates the already loaded `GameAssembly.dylib`, resolves exported IL2CPP functions, finds `Unity.InputSystem`, checks that `Gamepad.current` has the expected class, and calls `InputSystem.RegisterLayoutOverride` to override eight digital button positions. It leaves the existing A/B, stick axes, triggers and D-pad definitions intact.

The game executable, data and saves are not patched on disk. On the original test system the observed controller behavior was corrected. The runtime success log was not captured, so exact runtime execution details have not been independently verified. This is an experimental in-process modification, not an official Unity or game update.

## Troubleshooting / removal

- Controller works in Steam but not in the game: verify the Xbox Bluetooth mode and symptoms above. Switch Pro mode is not a supported workaround here.
- Compilation fails: confirm Apple Command Line Tools are installed and the game executable is Intel (`file` in Terminal).
- Wrong mapping remains: verify the HID identity/report length, remove other controllers, and launch using the script. A different report layout may need a different fix.
- No later logs: not necessarily a failure; test the actual buttons. The v0.1 diagnostics are limited. For a script launch, inspect `~/mystia-pad-fix/run.log`. Do not post raw logs containing usernames, Steam IDs or save data.
- Game crashes or a game update changes compatibility: stop using the patch and restore normal startup. This project does not guarantee compatibility with future builds or achievement/overlay/cloud behavior.
- To uninstall: quit the game, **clear the Steam launch options**, then delete `~/mystia-pad-fix/` and the downloaded script if desired. No Steam file verification should be necessary because no original game files are changed.

## References

- [Unity Input System 1.3.0: XboxGamepadMacOS.cs](https://github.com/Unity-Technologies/InputSystem/blob/1.3.0/Packages/com.unity.inputsystem/InputSystem/Plugins/XInput/XboxGamepadMacOS.cs)
- [Unity Input System 1.3.0: XInputSupport.cs](https://github.com/Unity-Technologies/InputSystem/blob/1.3.0/Packages/com.unity.inputsystem/InputSystem/Plugins/XInput/XInputSupport.cs)
- [Unity forum: macOS Xbox One Bluetooth controller mapping](https://discussions.unity.com/t/macos-xbox-one-bluetooth-controller-mapping/854965)
- [SDL Xbox One HID driver](https://github.com/libsdl-org/SDL/blob/main/src/joystick/hidapi/SDL_hidapi_xboxone.c)

## License and disclaimer

MIT. See [LICENSE](LICENSE). This repository contains only the independently written patch script and documentation, not proprietary game binaries, game assets, save files or Unity source code. All game and platform names belong to their respective owners. Not affiliated with the developers of Touhou Mystia's Izakaya, Unity, Valve, Microsoft or Flydigi. Use at your own risk.

---

## A Note from the Author

This project came out of **less than two hours of conversation with ChatGPT in its regular Chat mode**.

Throughout the process, all I did was run the commands provided by GPT, share information about my setup, and report the test results. In less than two hours, the problem was completely resolved — with what I believe is a lasting solution.

The idea that an ordinary person like me could fix a bug in a game, however small, would have seemed unimaginable to me before the rise of AI. Especially considering how much technical stuff we analyzed that I barely understood myself. 🤣

The AI era really has made things easier for many people. It allows more of us to experience the benefits of technology firsthand and tackle problems we previously wouldn't have known how to approach.

That's also one of the reasons I decided to open-source this project. Hopefully, it will help other players experiencing the same issue.
