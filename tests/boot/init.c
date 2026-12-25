/* The only program of the small systems on the emulated machine of run.sh: says on the serial port what was
   started, writes the firmware's boot entries if it is given some (/vars), and switches the machine off. */
#include <dirent.h>
#include <fcntl.h>
#include <stdio.h>
#include <string.h>
#include <termios.h>
#include <sys/mount.h>
#include <sys/reboot.h>
#include <sys/stat.h>
#include <unistd.h>

int main(void) {
    static char buffer[65536], from[600], to[600];
    mkdir("/proc", 0755); mkdir("/dev", 0755); mkdir("/sys", 0755);
    mount("proc", "/proc", "proc", 0, 0);
    mount("dev", "/dev", "devtmpfs", 0, 0);
    mount("sys", "/sys", "sysfs", 0, 0);
    int out = open("/dev/ttyS0", O_WRONLY);
    DIR *vars = opendir("/vars");
    if (vars) {
        mount("efi", "/sys/firmware/efi/efivars", "efivarfs", 0, 0);
        for (struct dirent *e; (e = readdir(vars));) {
            if (e->d_name[0] == '.') continue;
            snprintf(from, sizeof from, "/vars/%s", e->d_name);
            snprintf(to, sizeof to, "/sys/firmware/efi/efivars/%s", e->d_name);
            int in = open(from, O_RDONLY), var = open(to, O_WRONLY | O_CREAT, 0644);
            ssize_t n = read(in, buffer, sizeof buffer);
            dprintf(out, "%s %s\n", write(var, buffer, n) == n ? "WROTE" : "CANNOT WRITE", e->d_name);
            close(var);
        }
    }
    int in = open("/proc/cmdline", O_RDONLY);
    ssize_t n = read(in, buffer, sizeof buffer);
    dprintf(out, "\nSTARTED ");
    write(out, buffer, n > 0 ? n : 0);
    tcdrain(out);
    reboot(RB_POWER_OFF);
    return 0;
}
