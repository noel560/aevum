// Sends real key events to a nested KWin (org.kde.KWin.EIS.RemoteDesktop), for tests that
// need input, such as the window switcher. Arguments are evdev key codes: "+56" presses,
// "-56" releases, "500ms" waits.
#include <libei.h>
#include <poll.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <systemd/sd-bus.h>
#include <unistd.h>

static struct ei_device *keyboard;
static bool resumed;

static void dispatch(struct ei *ei, int timeout)
{
    struct pollfd p = { .fd = ei_get_fd(ei), .events = POLLIN };
    poll(&p, 1, timeout);
    ei_dispatch(ei);
    for (struct ei_event *e; (e = ei_get_event(ei)); ei_event_unref(e)) {
        switch (ei_event_get_type(e)) {
        case EI_EVENT_SEAT_ADDED:
            ei_seat_bind_capabilities(ei_event_get_seat(e), EI_DEVICE_CAP_KEYBOARD, NULL);
            break;
        case EI_EVENT_DEVICE_ADDED:
            if (ei_device_has_capability(ei_event_get_device(e), EI_DEVICE_CAP_KEYBOARD))
                keyboard = ei_device_ref(ei_event_get_device(e));
            break;
        case EI_EVENT_DEVICE_RESUMED:
            if (ei_event_get_device(e) == keyboard)
                resumed = true;
            break;
        default:
            break;
        }
    }
}

int main(int argc, char **argv)
{
    sd_bus *bus = NULL;
    sd_bus_message *reply = NULL;
    sd_bus_error error = SD_BUS_ERROR_NULL;
    int fd = -1, cookie = 0;
    if (sd_bus_open_user(&bus) < 0
        || sd_bus_call_method(bus, "org.kde.KWin", "/org/kde/KWin/EIS/RemoteDesktop",
                              "org.kde.KWin.EIS.RemoteDesktop", "connectToEIS", &error, &reply, "i", 1) < 0
        || sd_bus_message_read(reply, "hi", &fd, &cookie) < 0) {
        fprintf(stderr, "connectToEIS: %s\n", error.message ? error.message : "failed");
        return 1;
    }
    struct ei *ei = ei_new_sender(NULL);
    ei_configure_name(ei, "aevum-test");
    if (ei_setup_backend_fd(ei, dup(fd)) != 0)
        return 1;
    for (int i = 0; i < 100 && !resumed; i++)
        dispatch(ei, 50);
    if (!resumed) {
        fprintf(stderr, "no keyboard device\n");
        return 1;
    }
    ei_device_start_emulating(keyboard, 1);
    for (int i = 1; i < argc; i++) {
        if (strstr(argv[i], "ms")) {
            usleep(atoi(argv[i]) * 1000);
            continue;
        }
        ei_device_keyboard_key(keyboard, atoi(argv[i] + 1), argv[i][0] == '+');
        ei_device_frame(keyboard, ei_now(ei));
        dispatch(ei, 30);
    }
    ei_device_stop_emulating(keyboard);
    dispatch(ei, 100);
    return 0;
}
