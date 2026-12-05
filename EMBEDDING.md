# Embedding Appainter

Appainter runs as a Flutter Web app inside a sandboxed iframe. The host loads the theme, chooses the light or dark variant and saves the edited JSON using its own storage and authorization. The editor works with a JavaScript host, Flutter Web or any other frontend that can use `postMessage`.

## Build

From the Appainter checkout, use Flutter 3.38.10 via FVM or set `APPAINTER_FLUTTER` to the absolute path of that SDK's `flutter` executable.

```sh
APPAINTER_BASE_HREF=/theme-editor/ bash tool/build_embedded.sh
```

Publish the entire `build/embedded/` directory at `/theme-editor/`. The build helper resolves the workspace lockfile, runs code generation and compiles `lib/embedded.dart`. Pass a directory as its first argument to change the output. Use a base path with leading and trailing slashes, matching the URL where you publish the build.

Serve the output with `Access-Control-Allow-Origin: *` so the sandboxed editor can load CanvasKit, fonts and other assets. The iframe sends requests with opaque origin `null`. The standalone entrypoint is `lib/main.dart` and continues to support exporting to a file.

Appainter, its code generator, annotations and example share a Dart workspace and lockfile. To work on the editor, put Flutter 3.38.10 on your PATH and run these commands from the checkout.

```sh
bash tool/flutter.sh pub get --enforce-lockfile
dart run melos list
dart run melos run generate --no-select
dart run melos run test:editor --no-select
```

See the project's [license](LICENSE) when distributing the editor.

## Host contract

Set the iframe's sandbox to `allow-scripts`. Generate a fresh random `channel` and send it as a query parameter on the editor URL. Each message is a JSON string with the following fields.

| Field | Value |
| --- | --- |
| `protocol` | `appainter.embed.v1` |
| `channel` | The value from this iframe's URL |
| `type` | One of the message types below |
| `payload` | The data for the message |

| Message | Direction | Payload |
| --- | --- | --- |
| `ready` | Editor → host | `null`. The editor retries until it receives `init`. |
| `init` | Host → editor | An object with required `variant` (`light` or `dark`), optional `themeJson` string, optional `language` (`en`, `pt` or `es`) and optional `saveLabel` string. |
| `save` | Editor → host | The exported theme as a JSON string. Its `colorScheme.brightness` matches the variant. |
| `saveResult` | Host → editor | Boolean. Reply after storage succeeds or fails so the editor can report the result and re-enable the save button. |

Pass `null` or omit `themeJson` to use the editor's defaults for that brightness. Store the complete exported string and send it back on subsequent opens. The optional `appainterFontFamily` field holds the Google Fonts family chosen for the theme. Use two storage keys if the host supports both light and dark.

The host checks `event.source === iframe.contentWindow`, `event.origin === 'null'`, the protocol and the channel before accepting either message from the editor. The editor checks its parent window, the configured host origin and the channel. With the opaque iframe origin, the parent uses `'*'` as the outgoing target and sends only theme data. Keep authentication tokens, tenant selection and storage permissions in the host.

### JavaScript host example

This example uses `localStorage` to keep one light theme in the current browser. Replace the storage calls with your application's authenticated load and save operations to publish themes to other users.

```html
<main id="editor"></main>
<script type="module">
  const protocol = "appainter.embed.v1";
  const channel = crypto.randomUUID();
  const variant = "light";
  const storageKey = `theme/${variant}`;
  const editorUrl = new URL("/theme-editor/index.html", location.origin);
  editorUrl.searchParams.set("channel", channel);

  const iframe = document.createElement("iframe");
  iframe.title = "Theme editor";
  iframe.setAttribute("sandbox", "allow-scripts");
  iframe.style.cssText = "width:100%;height:85vh;border:0";

  function send(type, payload) {
    iframe.contentWindow.postMessage(
      JSON.stringify({ protocol, channel, type, payload }),
      "*",
    );
  }

  function receive(event) {
    if (event.source !== iframe.contentWindow || event.origin !== "null" ||
        typeof event.data !== "string") return;
    let message;
    try {
      message = JSON.parse(event.data);
    } catch {
      return;
    }
    if (message?.protocol !== protocol || message.channel !== channel) return;

    if (message.type === "ready") {
      send("init", {
        variant,
        themeJson: localStorage.getItem(storageKey),
        language: "en",
      });
    } else if (message.type === "save") {
      let saved = false;
      try {
        if (typeof message.payload !== "string") throw new Error("Invalid theme");
        const theme = JSON.parse(message.payload);
        if (theme?.colorScheme?.brightness !== variant) throw new Error("Invalid variant");
        localStorage.setItem(storageKey, message.payload);
        saved = true;
      } finally {
        send("saveResult", saved);
      }
    }
  }

  window.addEventListener("message", receive);
  window.addEventListener("pagehide", () => {
    window.removeEventListener("message", receive);
  }, { once: true });
  iframe.src = editorUrl;
  document.querySelector("#editor").append(iframe);
</script>
```

For a single-page app, remove the listener when the iframe is unmounted. Validate the theme against the application's supported format before persisting it.

### Editor on a different origin

Build with a comma-separated list of trusted parent origins.

```sh
APPAINTER_ALLOWED_PARENT_ORIGINS=https://admin.example.com,https://tools.example.com \
  APPAINTER_BASE_HREF=/theme-editor/ bash tool/build_embedded.sh
```

In the host, point `editorUrl` at the editor's deployed URL and set `editorUrl.searchParams.set("parentOrigin", location.origin)`. The configured values are full origins with scheme, hostname and port when applicable. With no `parentOrigin`, the editor expects the parent on its own deployment origin.
