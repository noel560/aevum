#!/usr/bin/env python3
"""Stands in for the SDDM daemon in session/login-proba.sh: talks to the login screen as sddm 0.21 does
(QDataStream over a local socket) and starts it. The right password is "jo".

login-proba.py <socket> <log> <command...>   ends with the login screen; the log has a line for each event.
"""
import os
import socket
import struct
import subprocess
import sys
import time

path, log, *command = sys.argv[1:]
CONNECT, LOGIN = 0, 1
CAPABILITIES, HOST_NAME, SUCCEEDED, FAILED = 1, 0, 2, 3


def note(text):
    with open(log, "a") as f:
        f.write(text + "\n")


def number(n):
    return struct.pack(">I", n)


def string(text):
    data = text.encode("utf-16-be")
    return number(len(data)) + data


def take_string(data):
    size = struct.unpack(">I", data[:4])[0]
    size = 0 if size == 0xFFFFFFFF else size
    return data[4:4 + size].decode("utf-16-be"), data[4 + size:]


server = socket.socket(socket.AF_UNIX)
server.bind(path)
server.listen(1)
server.settimeout(20)
greeter = subprocess.Popen(command)
try:
    peer, _ = server.accept()
except TimeoutError:
    note("no connection")
    greeter.kill()
    sys.exit(1)
while data := peer.recv(65536):
    kind, data = struct.unpack(">I", data[:4])[0], data[4:]
    if kind == CONNECT:
        note("connected")
        peer.sendall(number(CAPABILITIES) + number(7))  # power off, restart, sleep
        peer.sendall(number(HOST_NAME) + string("proba"))
    elif kind == LOGIN:
        user, data = take_string(data)
        password, data = take_string(data)
        good = password == "jo"
        note(f"login {user} {'right' if good else 'wrong'}")
        time.sleep(1)
        peer.sendall(number(SUCCEEDED if good else FAILED))
    else:
        note(f"message {kind}")
note(f"closed {greeter.wait(10)}")
