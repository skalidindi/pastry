// A lite Pastry that runs in the page. Nothing leaves the tab: clips live in memory and vanish on reload.
//
// Inputs:  sample clips, plus anything the visitor copies on this page or pastes into it (the app records every copy,
//          so a paste from another app counts as one).
// Output:  the strip docked at the bottom of the hero. ⇧⌘V (Ctrl+Shift+V elsewhere) shows and hides it. Return
//          pastes the selected card into the note and puts it on the real clipboard.
//
// Example: select "Free, with no account" and press ⌘C. A Text card from "This page" slides in first.
const minutes = (m) => Date.now() - m * 60_000;

(() => {
    const root = document.querySelector(".desktop");
    if (!root) return;

    const isMac = /Mac|iPhone|iPad/.test(navigator.platform || navigator.userAgent);
    const MOD = isMac ? "⌘" : "Ctrl+";

    // Header colors per source app, as the app derives them from app icons.
    const APPS = {
        pages: { name: "Pages", color: "#f08c33" },
        terminal: { name: "Terminal", color: "#2b2b2b" },
        messages: { name: "Messages", color: "#45b34d" },
        figma: { name: "Figma", color: "#a24dda" },
        finder: { name: "Finder", color: "#387af5" },
        notes: { name: "Notes", color: "#e3b21a" },
        slack: { name: "Slack", color: "#4a154b" },
        page: { name: "This page", color: "#b56818" },
        elsewhere: { name: "Another app", color: "#2196b0" },
    };

    const BOARDS = [
        { id: "trip", name: "Trip", color: "#f5424d" },
        { id: "launch", name: "Launch", color: "#f79429" },
        { id: "swift", name: "Swift", color: "#1a8fff" },
    ];

    let nextID = 1;
    const make = (fields) => ({ id: nextID++, boards: [], ...fields });

    // The same history as the app's --demo mode (Sources/Pastry/Debug/SampleData.swift).
    let clips = [
        make({
            kind: "text",
            app: "pages",
            date: minutes(240),
            keyword: "notes",
            text: "Release notes draft\nPastry 1.2 adds shelves you can share between Macs with AirDrop, a faster search index, and a command for AI tools that reads your history without it ever leaving this machine.",
        }),
        make({
            kind: "link",
            app: "messages",
            date: minutes(2 * 1440),
            boards: ["trip"],
            text: "https://maps.apple.com/?address=Lisbon,%20Portugal&q=Time%20Out%20Market",
            title: "Time Out Market Lisboa",
            art: "linear-gradient(135deg,#8ec5ff,#4b7bec 55%,#a9c9ff)",
        }),
        make({
            kind: "code",
            app: "terminal",
            date: minutes(14 * 1440),
            boards: ["swift"],
            text: "struct Point: Hashable {\n    var x = 0.0\n    var y = 0.0\n\n    var length: Double {\n        (x * x + y * y)\n            .squareRoot()\n    }\n}",
        }),
        make({ kind: "file", app: "finder", date: minutes(3 * 1440), text: "2026-receipts.zip" }),
        make({ kind: "color", app: "figma", date: minutes(4 * 1440), text: "#5E5CE6" }),
        make({
            kind: "text",
            app: "notes",
            date: minutes(6 * 1440),
            boards: ["launch"],
            text: "Launch checklist\nShip the beta to testers by Thursday at 4 pm, then post the changelog and update the Homebrew cask.",
        }),
        make({
            kind: "link",
            app: "slack",
            date: minutes(9 * 1440),
            boards: ["swift"],
            text: "https://www.swift.org/documentation/concurrency",
            title: "Swift Concurrency — Swift.org",
            art: "linear-gradient(135deg,#f9a03f,#f0565b 60%,#b23a8a)",
        }),
    ];

    // ---- Classifying copied text -------------------------------------------------------------------------------

    const HEX = /^#(?:[0-9a-f]{3}|[0-9a-f]{6})$/i;
    const URLISH = /^https?:\/\/\S+$/i;
    const CODEISH = /[{};]\s*$|^\s*(?:func|def|const|let|var|import|struct|class|return|if|for|SELECT|<\w+)[\s(]/im;

    function classify(text) {
        const t = text.trim();
        if (HEX.test(t)) return "color";
        if (URLISH.test(t)) return "link";
        if (t.includes("\n") && CODEISH.test(t)) return "code";
        return "text";
    }

    let arrivedID = null;
    function addClip(text, app) {
        const t = text.replace(/\r\n/g, "\n");
        if (!t.trim()) return;
        // Copying the same thing again moves it to the front, like the app.
        clips = clips.filter((c) => c.text !== t);
        const kind = classify(t);
        const clip = make({ kind, app, date: Date.now(), text: kind === "color" ? t.trim() : t });
        if (kind === "link") {
            try {
                clip.title = new URL(t.trim()).hostname.replace(/^www\./, "");
            } catch {
                clip.title = t;
            }
            clip.art = "linear-gradient(135deg,#ffd9a8,#e9a35a 60%,#b56818)";
        }
        clips.unshift(clip);
        arrivedID = clip.id;
        Object.assign(state, { filter: "all", query: "", selected: 0 });
        search.value = "";
        render();
        flash(open ? "Copied to Pastry" : `Copied. Press ${shortcutLabel()} to see it.`);
    }

    // ---- State ---------------------------------------------------------------------------------------------------

    const state = { query: "", filter: "all", selected: 0 };
    let open = true;

    const $ = (sel) => root.querySelector(sel);
    const strip = $(".strip");
    const cards = $(".cards");
    const search = $(".strip-search input");
    const chips = $(".chips");
    const note = $(".note");
    const toast = $(".toast");
    const reopen = $(".reopen");

    const shortcutLabel = () => (isMac ? "⇧⌘V" : "Ctrl+Shift+V");
    if (!isMac) reopen.querySelector(".keys").replaceChildren(...["Ctrl", "⇧", "V"].map((k) => el("kbd", null, k)));

    function visible() {
        const q = state.query.trim().toLowerCase();
        return (
            clips
                .filter((c) => {
                    if (state.filter !== "all" && !c.boards.includes(state.filter)) return false;
                    if (!q) return true;
                    return [c.text, c.title, c.kind, APPS[c.app].name, c.keyword].some(
                        (v) => v && v.toLowerCase().includes(q),
                    );
                })
                // A typed keyword brings its card first, as in the app.
                .toSorted((a, b) => (q ? (b.keyword === q) - (a.keyword === q) : 0))
        );
    }

    // ---- Rendering -----------------------------------------------------------------------------------------------

    const rtf = new Intl.RelativeTimeFormat(undefined, { numeric: "auto" });
    function ago(date) {
        let v = (date - Date.now()) / 1000;
        if (Math.abs(v) < 45) return "Just now";
        const steps = [
            [60, "second"],
            [60, "minute"],
            [24, "hour"],
            [7, "day"],
            [4.35, "week"],
            [12, "month"],
            [Infinity, "year"],
        ];
        for (const [size, unit] of steps) {
            if (Math.abs(v) < size) return rtf.format(Math.round(v), unit);
            v /= size;
        }
    }

    function el(tag, cls, text) {
        const n = document.createElement(tag);
        if (cls) n.className = cls;
        if (text != null) n.textContent = text;
        return n;
    }

    const KIND_LABEL = { text: "Text", link: "Link", code: "Code", color: "Color", file: "File" };

    function body(c) {
        const b = el("div", `card-body ${c.kind}`);
        if (c.kind === "color") {
            b.style.background = c.text;
            const n = parseInt(c.text.slice(1).replace(/^(.)(.)(.)$/, "$1$1$2$2$3$3"), 16);
            const [r, g, bl] = [n >> 16, (n >> 8) & 255, n & 255];
            b.append(el("strong", null, c.text.toUpperCase()), el("span", null, `rgb(${r}, ${g}, ${bl})`));
            // Dark text on light swatches, so the hex stays readable.
            if (0.299 * r + 0.587 * g + 0.114 * bl > 160) b.classList.add("light");
        } else if (c.kind === "link") {
            const art = el("div", "link-art");
            art.style.background = c.art;
            b.append(art, el("strong", null, c.title), el("span", null, c.text.replace(/^https?:\/\//, "")));
        } else if (c.kind === "code") {
            b.append(el("pre", null, c.text));
        } else if (c.kind === "file") {
            b.append(el("div", "file-icon", "ZIP"), el("span", null, c.text));
        } else {
            const [first, ...rest] = c.text.trim().split("\n");
            if (rest.length) b.append(el("strong", null, first), el("p", null, rest.join("\n")));
            else b.append(el("p", null, first));
        }
        return b;
    }

    function card(c, i) {
        const n = el("li", "card");
        n.id = `clip-${c.id}`;
        n.setAttribute("role", "option");
        n.setAttribute("aria-selected", String(i === state.selected));
        n.setAttribute("aria-label", `${KIND_LABEL[c.kind]} from ${APPS[c.app].name}, ${ago(c.date)}`);
        if (c.id === arrivedID) n.classList.add("new");
        // Like the app: the header takes a pale wash of the source app's color, with the app's badge at the end.
        n.style.setProperty("--app", APPS[c.app].color);
        const head = el("div", "card-head");
        head.append(el("span", "kind", KIND_LABEL[c.kind]), el("span", "time", ago(c.date)));
        if (c.keyword) head.append(el("span", "keyword", c.keyword));
        for (const id of c.boards) {
            const dot = el("span", "dot");
            dot.style.background = BOARDS.find((b) => b.id === id).color;
            head.append(dot);
        }
        const badge = el("span", "app-badge", APPS[c.app].name[0]);
        badge.setAttribute("aria-hidden", "true");
        head.append(badge);
        n.append(head, body(c));
        if (c.kind !== "color" && c.kind !== "link") n.append(el("div", "card-foot", `From ${APPS[c.app].name}`));
        if (i < 9) n.append(el("span", "quick", `${MOD}${i + 1}`));
        n.addEventListener("click", () => {
            state.selected = i;
            render();
            cards.focus({ preventScroll: true });
        });
        n.addEventListener("dblclick", () => paste(c));
        return n;
    }

    function renderChips() {
        chips.replaceChildren();
        for (const o of [{ id: "all", name: "Clipboard" }, ...BOARDS]) {
            const b = el("button", "chip");
            b.type = "button";
            b.setAttribute("aria-pressed", String(state.filter === o.id));
            if (o.color) {
                const d = el("span", "dot");
                d.style.background = o.color;
                b.append(d);
            }
            b.append(document.createTextNode(o.name));
            b.addEventListener("click", () => {
                state.filter = o.id;
                state.selected = 0;
                render();
            });
            chips.append(b);
        }
    }

    function render() {
        const list = visible();
        state.selected = Math.max(0, Math.min(state.selected, list.length - 1));
        cards.replaceChildren(...list.map(card));
        if (!list.length)
            cards.append(
                el("li", "empty", state.query ? "No matches. Try another word." : "Nothing on this shelf yet."),
            );
        renderChips();
        arrivedID = null;
        const sel = list[state.selected];
        if (sel) {
            cards.setAttribute("aria-activedescendant", `clip-${sel.id}`);
            const node = document.getElementById(`clip-${sel.id}`);
            // Scroll the strip only, never the page.
            const left = node.offsetLeft - cards.clientWidth / 2 + node.offsetWidth / 2;
            cards.scrollTo({
                left,
                behavior: matchMedia("(prefers-reduced-motion: reduce)").matches ? "auto" : "smooth",
            });
        } else {
            cards.removeAttribute("aria-activedescendant");
        }
        $(".paste-action").disabled = !sel;
    }

    // ---- Opening, closing, pasting -------------------------------------------------------------------------------

    function setOpen(value, { focus = true } = {}) {
        open = value;
        strip.classList.toggle("open", open);
        strip.inert = !open;
        reopen.hidden = open;
        if (open) {
            state.selected = 0;
            render();
            if (focus) cards.focus({ preventScroll: true });
        } else {
            state.query = "";
            search.value = "";
            if (focus) note.focus({ preventScroll: true });
        }
    }

    function insertIntoNote(text) {
        note.focus({ preventScroll: true });
        const { selectionStart: s, selectionEnd: e, value } = note;
        note.value = value.slice(0, s) + text + value.slice(e);
        note.selectionStart = note.selectionEnd = s + text.length;
    }

    // The demo's own clipboard writes fire no copy event, but guard anyway so a paste never records itself.
    let ownText = null;
    function paste(c, plain = false) {
        const text = plain ? c.text.replace(/\s+/g, " ").trim() : c.text;
        setOpen(false, { focus: false });
        insertIntoNote(text);
        ownText = text;
        navigator.clipboard?.writeText(text).catch(() => {});
        clips = [c, ...clips.filter((x) => x !== c)];
        flash("Pasted into the note");
    }

    let toastTimer;
    function flash(message) {
        toast.textContent = message;
        toast.style.bottom = open ? "" : "96px";
        toast.classList.add("show");
        clearTimeout(toastTimer);
        toastTimer = setTimeout(() => toast.classList.remove("show"), 2200);
    }

    // ---- Events ------------------------------------------------------------------------------------------------

    const isShortcut = (e) => e.shiftKey && (isMac ? e.metaKey : e.ctrlKey) && e.key.toLowerCase() === "v";
    const inStrip = () => strip.contains(document.activeElement);

    document.addEventListener("keydown", (e) => {
        if (isShortcut(e)) {
            // Also stops "Paste and Match Style" in text fields, so the shortcut means what it means in Pastry.
            e.preventDefault();
            setOpen(!open);
            return;
        }
        if (!open || !inStrip()) return;
        const list = visible();
        if ((isMac ? e.metaKey : e.ctrlKey) && /^[1-9]$/.test(e.key)) {
            e.preventDefault();
            const c = list[Number(e.key) - 1];
            if (c) paste(c);
            return;
        }
        const step = { ArrowRight: 1, ArrowDown: 1, ArrowLeft: -1, ArrowUp: -1 }[e.key];
        // Left and right move the caret while there's text in search.
        const editing = document.activeElement === search && search.value && /^Arrow(Left|Right)$/.test(e.key);
        if (step && !editing) {
            e.preventDefault();
            state.selected = Math.max(0, Math.min(state.selected + step, list.length - 1));
            render();
        } else if (e.key === "Enter") {
            e.preventDefault();
            if (list[state.selected]) paste(list[state.selected], e.shiftKey);
        } else if (e.key === "Escape") {
            e.preventDefault();
            setOpen(false);
        } else if (e.key.length === 1 && !e.metaKey && !e.ctrlKey && document.activeElement !== search) {
            // Typing with the strip open searches, as in the app.
            search.focus();
        }
    });

    // What the visitor copies on this page becomes a card.
    document.addEventListener("copy", () => {
        const text =
            document.activeElement === note
                ? note.value.slice(note.selectionStart, note.selectionEnd)
                : String(document.getSelection() || "");
        addClip(text, "page");
    });

    // A paste brings in something copied elsewhere. In the note it still pastes; anywhere else it only records.
    document.addEventListener("paste", (e) => {
        const text = e.clipboardData?.getData("text/plain") ?? "";
        if (e.target !== note && e.target !== search) e.preventDefault();
        if (text && text !== ownText) addClip(text, "elsewhere");
    });

    search.addEventListener("input", () => {
        state.query = search.value;
        state.selected = 0;
        render();
    });
    reopen.addEventListener("click", () => setOpen(true));
    $(".paste-action").addEventListener("click", () => {
        const c = visible()[state.selected];
        if (c) paste(c);
    });

    for (const b of document.querySelectorAll("[data-copy]")) {
        b.addEventListener("click", async () => {
            const label = b.querySelector(".copy-state");
            try {
                await navigator.clipboard.writeText(b.dataset.copy);
                label.textContent = "Copied";
                addClip(b.dataset.copy, "page");
            } catch {
                label.textContent = "Select and copy";
            }
            setTimeout(() => (label.textContent = "Copy"), 1800);
        });
    }

    // Paste after the note's text until the visitor puts the cursor somewhere else.
    note.selectionStart = note.selectionEnd = note.value.length;
    setOpen(true, { focus: false });
})();
