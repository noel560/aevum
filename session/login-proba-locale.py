#!/usr/bin/env python3
"""Stands in for systemd-localed on the private system bus of session/login-proba.sh: the layout of the
system, for KWin (--locale1) and for session/aevum-login-xsetup.

login-proba-locale.py <layouts> <variants>
"""
import sys

from gi.repository import Gio, GLib

values = {"X11Layout": sys.argv[1], "X11Variant": sys.argv[2], "X11Model": "", "X11Options": ""}
node = Gio.DBusNodeInfo.new_for_xml(
    '<node><interface name="org.freedesktop.locale1">'
    + "".join(f'<property name="{name}" type="s" access="read"/>' for name in values)
    + "</interface></node>")


def get(connection, sender, path, interface, name):
    return GLib.Variant("s", values[name])


def acquired(connection, name):
    connection.register_object("/org/freedesktop/locale1", node.interfaces[0], None, get, None)


Gio.bus_own_name(Gio.BusType.SYSTEM, "org.freedesktop.locale1", 0, acquired, None, None)
GLib.MainLoop().run()
