// Real pointer events into a nested KWin (org.kde.KWin.EIS.RemoteDesktop): "x,y" moves the
// pointer there (absolute), "click" presses and releases the left button ("rclick" the right), "down" and "up" only
// press or release it (dragging), "scroll:3" turns the wheel three notches down (negative: up),
// "500ms" waits.
#include <libei.h>
#include <linux/input-event-codes.h>
#include <poll.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <systemd/sd-bus.h>
#include <unistd.h>

static struct ei_device *abs_dev, *btn_dev, *scroll_dev;
static int resumed;

static void dispatch(struct ei *ei, int timeout)
{
    struct pollfd p = { .fd = ei_get_fd(ei), .events = POLLIN };
    poll(&p, 1, timeout);
    ei_dispatch(ei);
    for (struct ei_event *e; (e = ei_get_event(ei)); ei_event_unref(e)) {
        struct ei_device *d = ei_event_get_device(e);
        switch (ei_event_get_type(e)) {
        case EI_EVENT_SEAT_ADDED:
            ei_seat_bind_capabilities(ei_event_get_seat(e), EI_DEVICE_CAP_POINTER_ABSOLUTE, EI_DEVICE_CAP_BUTTON, EI_DEVICE_CAP_POINTER, EI_DEVICE_CAP_SCROLL, NULL);
            break;
        case EI_EVENT_DEVICE_ADDED:
            if (!abs_dev && ei_device_has_capability(d, EI_DEVICE_CAP_POINTER_ABSOLUTE))
                abs_dev = ei_device_ref(d);
            if (!btn_dev && ei_device_has_capability(d, EI_DEVICE_CAP_BUTTON))
                btn_dev = ei_device_ref(d);
            if (!scroll_dev && ei_device_has_capability(d, EI_DEVICE_CAP_SCROLL))
                scroll_dev = ei_device_ref(d);
            break;
        case EI_EVENT_DEVICE_RESUMED:
            resumed++;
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
                              "org.kde.KWin.EIS.RemoteDesktop", "connectToEIS", &error, &reply, "i", 3) < 0
        || sd_bus_message_read(reply, "hi", &fd, &cookie) < 0) {
        fprintf(stderr, "connectToEIS: %s\n", error.message ? error.message : "failed");
        return 1;
    }
    struct ei *ei = ei_new_sender(NULL);
    ei_configure_name(ei, "aevum-test");
    if (ei_setup_backend_fd(ei, dup(fd)) != 0)
        return 1;
    for (int i = 0; i < 100 && !(abs_dev && btn_dev && resumed); i++)
        dispatch(ei, 50);
    if (!abs_dev || !btn_dev) {
        fprintf(stderr, "no pointer device\n");
        return 1;
    }
    ei_device_start_emulating(abs_dev, 1);
    if (btn_dev != abs_dev)
        ei_device_start_emulating(btn_dev, 2);
    if (scroll_dev && scroll_dev != abs_dev && scroll_dev != btn_dev)
        ei_device_start_emulating(scroll_dev, 3);
    for (int i = 1; i < argc; i++) {
        if (strstr(argv[i], "ms")) {
            usleep(atoi(argv[i]) * 1000);
        } else if (!strncmp(argv[i], "scroll:", 7) && scroll_dev) {
            for (int n = atoi(argv[i] + 7); n; n += n > 0 ? -1 : 1) {
                ei_device_scroll_discrete(scroll_dev, 0, n > 0 ? 120 : -120);
                ei_device_frame(scroll_dev, ei_now(ei));
                dispatch(ei, 30);
            }
        } else if (!strcmp(argv[i], "down") || !strcmp(argv[i], "up")) {
            ei_device_button_button(btn_dev, BTN_LEFT, !strcmp(argv[i], "down"));
            ei_device_frame(btn_dev, ei_now(ei));
        } else if (!strcmp(argv[i], "rclick")) {
            ei_device_button_button(btn_dev, BTN_RIGHT, true);
            ei_device_frame(btn_dev, ei_now(ei));
            dispatch(ei, 30);
            ei_device_button_button(btn_dev, BTN_RIGHT, false);
            ei_device_frame(btn_dev, ei_now(ei));
        } else if (!strcmp(argv[i], "click")) {
            ei_device_button_button(btn_dev, BTN_LEFT, true);
            ei_device_frame(btn_dev, ei_now(ei));
            dispatch(ei, 30);
            ei_device_button_button(btn_dev, BTN_LEFT, false);
            ei_device_frame(btn_dev, ei_now(ei));
        } else {
            double x = atof(argv[i]), y = atof(strchr(argv[i], ',') + 1);
            ei_device_pointer_motion_absolute(abs_dev, x, y);
            ei_device_frame(abs_dev, ei_now(ei));
        }
        dispatch(ei, 30);
    }
    ei_device_stop_emulating(abs_dev);
    dispatch(ei, 100);
    return 0;
}
