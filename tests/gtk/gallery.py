#!/usr/bin/env python3
"""The common controls of GTK 3 in one window, to look at the theme.  gallery.py controls|menu|popover|tabs|headerbar|dialog|focus"""
import sys
import gi
gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, GLib, Gtk

scene = sys.argv[1]
lorem = "\n".join(f"Line {n} of a longer text in a text view" for n in range(1, 30))


def row(*widgets, spacing=8):
    box = Gtk.Box(spacing=spacing)
    for w in widgets:
        box.pack_start(w, False, False, 0)
    return box


def button(text, style=None, sensitive=True, cls=Gtk.Button):
    b = cls(label=text)
    b.set_sensitive(sensitive)
    if style:
        b.get_style_context().add_class(style)
    return b


def scrolled(child, height):
    s = Gtk.ScrolledWindow(shadow_type=Gtk.ShadowType.IN, overlay_scrolling=False)
    s.set_size_request(-1, height)
    s.add(child)
    return s


def checks(cls):
    out = []
    first = None
    for text, active, inconsistent, sensitive in (("Off", 0, 0, 1), ("On", 1, 0, 1), ("Mixed", 0, 1, 1), ("Disabled", 0, 0, 0), ("Disabled on", 1, 0, 0)):
        c = cls(label=text)
        if cls is Gtk.RadioButton and text in ("Off", "On"):
            first = first or c
            if c is not first:
                c.join_group(first)
        c.set_active(active)
        c.set_inconsistent(inconsistent)
        c.set_sensitive(sensitive)
        out.append(c)
    return row(*out, spacing=14)


def menu():
    m = Gtk.Menu()
    for text in ("Open", "Open with", None, "Cut", "Paste", None, "Show hidden files", "By name", "By size"):
        if text is None:
            item = Gtk.SeparatorMenuItem()
        elif text == "Show hidden files":
            item = Gtk.CheckMenuItem(label=text, active=True)
        elif text.startswith("By"):
            item = Gtk.RadioMenuItem(label=text, active=text == "By name")
        else:
            item = Gtk.MenuItem(label=text)
        if text == "Open":
            group = Gtk.AccelGroup()
            item.add_accelerator("activate", group, ord("O"), Gdk.ModifierType.CONTROL_MASK, Gtk.AccelFlags.VISIBLE)
        if text == "Open with":
            item.set_submenu(Gtk.Menu())
        if text == "Paste":
            item.set_sensitive(False)
        m.append(item)
    m.show_all()
    return m


win = Gtk.Window(title="GTK 3 controls", default_width=940, default_height=620)
win.connect("destroy", Gtk.main_quit)
outer = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
win.add(outer)
bar = Gtk.MenuBar()
for text in ("File", "Edit", "View"):
    item = Gtk.MenuItem(label=text)
    item.set_submenu(menu())
    bar.append(item)
outer.add(bar)

columns = Gtk.Box(spacing=18, margin=14, homogeneous=True)
outer.pack_start(columns, True, True, 0)
left, right = (Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=12) for _ in "lr")
columns.pack_start(left, True, True, 0)
columns.pack_start(right, True, True, 0)

menu_button = button("Menu")
left.add(row(menu_button, button("Main", "suggested-action"), button("Delete", "destructive-action"), button("Disabled", None, False),
             button("Flat", "flat")))
linked = row(*[button(t, cls=Gtk.ToggleButton) for t in ("Day", "Week", "Month")], spacing=0)
linked.get_style_context().add_class("linked")
linked.get_children()[1].set_active(True)
combo = Gtk.ComboBoxText()
for t in ("First choice", "Second choice", "Third choice"):
    combo.append_text(t)
combo.set_active(0)
left.add(row(linked, combo))
entry = Gtk.Entry(text="Text field")
entry.set_size_request(130, -1)
left.add(row(entry, Gtk.Entry(placeholder_text="Placeholder", width_chars=10), Gtk.Entry(text="Disabled", sensitive=False, width_chars=8)))
search = Gtk.SearchEntry(placeholder_text="Search")
error = Gtk.Entry(text="Wrong", width_chars=8)
error.get_style_context().add_class("error")
left.add(row(search, Gtk.SpinButton.new_with_range(0, 100, 1), error))
left.add(checks(Gtk.CheckButton))
left.add(checks(Gtk.RadioButton))
switches = [Gtk.Switch(active=a, sensitive=s, valign=Gtk.Align.CENTER) for a, s in ((0, 1), (1, 1), (1, 0))]
left.add(row(*switches, Gtk.LinkButton(uri="https://example.org", label="Link")))
scale = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, 0, 100, 1)
scale.set_value(40)
left.add(scale)
left.add(Gtk.ProgressBar(fraction=.6, text="Copying", show_text=True))
text = Gtk.TextView(left_margin=8, top_margin=6)
text.get_buffer().set_text(lorem)
text.get_buffer().select_range(text.get_buffer().get_iter_at_offset(5), text.get_buffer().get_iter_at_offset(16))
left.pack_start(scrolled(text, 110), True, True, 0)

store = Gtk.ListStore(bool, str, str)
for n in range(16):
    store.append([n % 3 == 0, f"Document {n + 1}.txt", f"{n * 13 + 4} KB"])
tree = Gtk.TreeView(model=store)
tree.append_column(Gtk.TreeViewColumn("", Gtk.CellRendererToggle(), active=0))
for n, title in ((1, "Name"), (2, "Size")):
    tree.append_column(Gtk.TreeViewColumn(title, Gtk.CellRendererText(), text=n))
tree.get_selection().select_path(3)
lst = Gtk.ListBox()
for n, t in enumerate(("Wi-Fi", "Bluetooth", "Sound", "Displays")):
    r = Gtk.ListBoxRow()
    r.add(row(Gtk.Label(label=t, margin=8), Gtk.CheckButton(active=n % 2 == 0)))
    lst.add(r)
lst.select_row(lst.get_row_at_index(1))
book = Gtk.Notebook()
book.append_page(scrolled(tree, 190), Gtk.Label(label="Table"))
book.append_page(scrolled(lst, 190), Gtk.Label(label="List"))
book.append_page(Gtk.Calendar(), Gtk.Label(label="Calendar"))
right.pack_start(book, True, True, 0)
frame = Gtk.Frame(label="List")
lst2 = Gtk.ListBox()
for t in ("Documents", "Downloads", "Music"):
    r = Gtk.ListBoxRow()
    r.add(Gtk.Label(label=t, margin=7, xalign=0))
    lst2.add(r)
frame.add(lst2)
right.pack_start(frame, False, False, 0)
lst2.select_row(lst2.get_row_at_index(1))
if scene == "headerbar":
    header = Gtk.HeaderBar(title="GTK 3 controls", subtitle="A title bar of its own", show_close_button=True)
    header.pack_start(button("Open"))
    header.pack_end(button("Save", "suggested-action"))
    win.set_titlebar(header)
win.show_all()
book.set_current_page(2 if scene == "tabs" else 0)


def after():
    if scene == "menu":
        m = after.menu = menu()
        m.attach_to_widget(menu_button)
        m.popup_at_widget(menu_button, Gdk.Gravity.SOUTH_WEST, Gdk.Gravity.NORTH_WEST, None)
        m.select_item(m.get_children()[0])
    elif scene == "popover":
        p = after.popover = Gtk.Popover(relative_to=menu_button)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, margin=8)
        for t in ("New window", "Preferences", "About"):
            box.add(Gtk.ModelButton(text=t))
        p.add(box)
        box.show_all()
        p.popup()
    elif scene in ("dialog", "focus"):
        d = Gtk.MessageDialog(transient_for=win, modal=True, message_type=Gtk.MessageType.QUESTION, text="Allow the program to access this folder?",
                              secondary_text="~/Documents/Example\n\nIt will be able to read and change the files here.", title="Folder access request")
        d.add_buttons("Cancel", 0, "Allow", 1)
        # What Electron does for defaultId, here the harmless answer.
        d.set_default_response(0)
        check = Gtk.CheckButton(label="Don't ask again for this folder")
        d.get_message_area().add(check)
        d.show_all()
        d.get_widget_for_response(0).grab_focus()
        if scene == "focus":   # as after the Tab key
            d.set_focus_visible(True)
        b = d.get_widget_for_response(0)
        print("Cancel: has-focus", b.has_focus(), "has-default", b.has_default(), "focus ring", d.get_focus_visible(), flush=True)
    return False


GLib.timeout_add(500, after)
Gtk.main()
