import 'dart:js_interop';

@JS('document')
external _JsDocument get _document;

@JS('window')
external _JsWindow get _window;

extension type _JsDocument(JSObject _) implements JSObject {
  external _JsAnchorElement createElement(String tagName);
  external _JsBody? get body;
}

extension type _JsBody(JSObject _) implements JSObject {
  external void appendChild(_JsAnchorElement child);
  external void removeChild(_JsAnchorElement child);
}

extension type _JsAnchorElement(JSObject _) implements JSObject {
  external set href(String value);
  external set download(String value);
  external set rel(String value);
  external void click();
}

extension type _JsWindow(JSObject _) implements JSObject {
  external _JsWindow? open(String url, String target);
}

bool triggerApkDownloadImpl(String url) {
  try {
    final anchor = _document.createElement('a')
      ..href = url
      ..download = 'app-release.apk'
      ..rel = 'noopener';
    final body = _document.body;
    if (body != null) {
      body.appendChild(anchor);
      anchor.click();
      body.removeChild(anchor);
      return true;
    }
    anchor.click();
    return true;
  } catch (_) {
    try {
      _window.open(url, '_blank');
      return true;
    } catch (_) {
      return false;
    }
  }
}
