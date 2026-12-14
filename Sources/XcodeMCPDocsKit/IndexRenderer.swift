import Foundation

/// Renders `Documentations/index.html`: a menu that switches between the HTML docs generated
/// for each Xcode version, without loading anything external.
public struct IndexRenderer {
    public init() {}

    /// `documents` should already be in the order to display, e.g.
    /// `VersionedDocument.sortedByVersionDescending(...)`. `availableInJapanese` is the set of
    /// `fileName`s (matching `documents`) that also have a translation at `ja/<fileName>`; the
    /// language switcher is only rendered when at least one document has one.
    public func render(_ documents: [VersionedDocument], availableInJapanese: Set<String> = []) -> String {
        guard let first = documents.first else { return Self.emptyPage }

        let options = documents.enumerated()
            .map { index, document in
                let label = document.isBeta ? "Xcode \(document.version) (Beta)" : "Xcode \(document.version)"
                let jaAttr = availableInJapanese.contains(document.fileName) ? " data-ja=\"1\"" : ""
                return """
                <option value="\(escape(document.fileName))"\(index == 0 ? " selected" : "")\(jaAttr)>\(escape(label))</option>
                """
            }
            .joined(separator: "\n")

        let hasAnyTranslation = documents.contains { availableInJapanese.contains($0.fileName) }
        let langPicker = hasAnyTranslation ? """

        <select id="lang" aria-label="Language">
        <option value="en" selected>English</option>
        <option value="ja">日本語</option>
        </select>
        """ : ""

        return """
        <!DOCTYPE html>
        <html lang="en">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1">
        <title>Xcode MCP Docs</title>
        <style>
        \(Self.stylesheet)
        </style>
        </head>
        <body>
        <header>
        <div class="title-group">
        <h1>Xcode MCP Docs</h1>
        <p class="subtitle">docs for the tools xcode's built-in mcp server exposes, by version</p>
        </div>
        <select id="version" aria-label="Xcode version">
        \(options)
        </select>\(langPicker)
        </header>
        <iframe id="doc" src="\(escape(first.fileName))" title="Xcode MCP Docs"></iframe>
        <script>
        \(Self.script)
        </script>
        </body>
        </html>
        """
    }

    private func escape(_ text: String) -> String {
        text
            .replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}

// MARK: - Empty state

private extension IndexRenderer {
    static let emptyPage = """
    <!DOCTYPE html>
    <html lang="en">
    <head>
    <meta charset="utf-8">
    <title>Xcode MCP Docs</title>
    </head>
    <body>
    <p>No documentation has been generated yet. Run <code>xcode-mcp-docs generate</code>.</p>
    </body>
    </html>
    """
}

// MARK: - CSS / JS

private extension IndexRenderer {
    static let stylesheet = """
    :root {
      --bg: #ffffff;
      --border: #d8dce2;
      --text: #1c1e21;
      --muted: #6e7480;
    }
    @media (prefers-color-scheme: dark) {
      :root {
        --bg: #16181c;
        --border: #333840;
        --text: #e6e8eb;
        --muted: #9aa1ac;
      }
    }
    * { box-sizing: border-box; }
    html, body {
      margin: 0;
      height: 100%;
      background: var(--bg);
      color: var(--text);
      font-family: -apple-system, BlinkMacSystemFont, "Hiragino Sans", sans-serif;
    }
    header {
      display: flex;
      align-items: center;
      gap: 12px;
      padding: 10px 20px;
      border-bottom: 1px solid var(--border);
    }
    .title-group { display: flex; flex-direction: column; gap: 2px; }
    h1 { margin: 0; font-size: 15px; font-weight: 600; }
    .subtitle { margin: 0; font-size: 12px; color: var(--muted); }
    #version, #lang {
      font-size: 14px;
      padding: 5px 8px;
      color: var(--text);
      background: var(--bg);
      border: 1px solid var(--border);
      border-radius: 6px;
    }
    iframe {
      display: block;
      width: 100%;
      height: calc(100% - 45px);
      border: 0;
    }
    """

    static let script = """
    const select = document.getElementById('version');
    const lang = document.getElementById('lang');
    const frame = document.getElementById('doc');

    function toolAnchor() {
      const hash = window.location.hash.slice(1);
      if (!hash) return null;
      return hash.startsWith('tool-') ? hash : `tool-${hash}`;
    }

    // Falls back to English when the selected version has no Japanese translation
    // (the option's data-ja attribute, set by the renderer, says which ones do).
    function currentFile() {
      const option = select.options[select.selectedIndex];
      const hasJapanese = option && option.dataset.ja === '1';
      return lang && lang.value === 'ja' && hasJapanese ? `ja/${select.value}` : select.value;
    }

    function loadFrame() {
      const anchor = toolAnchor();
      const file = currentFile();
      frame.src = anchor ? `${file}#${anchor}` : file;
    }

    // `?v=27.3` / `?v=27.2-beta` picks a version and `?lang=ja` a language, so a specific
    // page can be linked to; unknown values are ignored and the defaults stay selected.
    const versionPrefix = 'xcode-';
    const versionSuffix = '-mcp-tools.html';

    function applyQuery() {
      const params = new URLSearchParams(window.location.search);
      const version = params.get('v');
      if (version) {
        const file = `${versionPrefix}${version}${versionSuffix}`;
        if ([...select.options].some(o => o.value === file)) select.value = file;
      }
      const language = params.get('lang');
      if (lang && language && [...lang.options].some(o => o.value === language)) lang.value = language;
    }

    // Keeps the address bar in sync with the menus, so the current page can be shared as is.
    function updateQuery() {
      const params = new URLSearchParams(window.location.search);
      params.set('v', select.value.slice(versionPrefix.length, -versionSuffix.length));
      if (lang) params.set('lang', lang.value);
      history.replaceState(null, '', `?${params}${window.location.hash}`);
    }

    function onMenuChange() {
      updateQuery();
      loadFrame();
    }

    select.addEventListener('change', onMenuChange);
    if (lang) lang.addEventListener('change', onMenuChange);
    window.addEventListener('hashchange', loadFrame);
    applyQuery();
    loadFrame();
    """
}
