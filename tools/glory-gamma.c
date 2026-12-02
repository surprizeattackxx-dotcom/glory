// glory-gamma KELVIN: warm the screen (night light) through wlr-gamma-control. Runs until it gets SIGTERM, fades in and out.
// The ramp belongs to the control object, so when this process ends the screen goes back to normal by itself.
#define _GNU_SOURCE
#include <math.h>
#include <poll.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
extern int prctl(int, ...);              // no linux headers on this system: declare it, PR_SET_PDEATHSIG is 1
#include <time.h>
#include <unistd.h>
#include <wayland-client.h>
#include "wlr-gamma-control-unstable-v1-client-protocol.h"

struct out { struct wl_output *wl; struct zwlr_gamma_control_v1 *ctl; uint32_t size; struct out *next; };
static struct wl_display *dpy; static struct wl_registry *reg;
static struct zwlr_gamma_control_manager_v1 *mgr; static struct out *outs;
static volatile sig_atomic_t quit = 0; static double cur = 6500, target = 6500;

static void factors(double k, double *r, double *g, double *b) {
    double t = k / 100.0, R, G, B;
    R = t <= 66 ? 255 : 329.698727446 * pow(t - 60, -0.1332047592);
    G = t <= 66 ? 99.4708025861 * log(t) - 161.1195681661 : 288.1221695283 * pow(t - 60, -0.0755148492);
    B = t >= 66 ? 255 : (t <= 19 ? 0 : 138.5177312231 * log(t - 10) - 305.0447927307);
    *r = fmin(255, fmax(0, R)) / 255; *g = fmin(255, fmax(0, G)) / 255; *b = fmin(255, fmax(0, B)) / 255;
}
static void apply(struct out *o) {
    if (!o->ctl || !o->size) return;
    double r, g, b, r0, g0, b0; factors(cur, &r, &g, &b); factors(6500, &r0, &g0, &b0);
    r /= r0; g /= g0; b /= b0;
    size_t n = o->size, bytes = n * 3 * sizeof(uint16_t);
    int fd = memfd_create("gamma", MFD_CLOEXEC); if (fd < 0 || ftruncate(fd, bytes) < 0) return;
    uint16_t *m = mmap(NULL, bytes, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0); if (m == MAP_FAILED) { close(fd); return; }
    for (size_t i = 0; i < n; i++) {
        double v = (double)i / (n - 1) * 65535.0;
        m[i] = (uint16_t)(v * fmin(1, r)); m[n + i] = (uint16_t)(v * fmin(1, g)); m[2 * n + i] = (uint16_t)(v * fmin(1, b));
    }
    munmap(m, bytes); zwlr_gamma_control_v1_set_gamma(o->ctl, fd); close(fd);
}
static void applyall(void) { for (struct out *o = outs; o; o = o->next) apply(o); wl_display_flush(dpy); }
static void on_size(void *d, struct zwlr_gamma_control_v1 *c, uint32_t size) { struct out *o = d; o->size = size; apply(o); }
static void on_failed(void *d, struct zwlr_gamma_control_v1 *c) { fprintf(stderr, "glory-gamma: the compositor refused a gamma ramp (another night light running?)\n"); exit(2); }
static const struct zwlr_gamma_control_v1_listener cl = { on_size, on_failed };
static void add_output(struct wl_output *wl) {
    struct out *o = calloc(1, sizeof *o); o->wl = wl; o->next = outs; outs = o;
    if (mgr) { o->ctl = zwlr_gamma_control_manager_v1_get_gamma_control(mgr, wl); zwlr_gamma_control_v1_add_listener(o->ctl, &cl, o); }
}
static void on_global(void *d, struct wl_registry *r, uint32_t name, const char *iface, uint32_t ver) {
    if (!strcmp(iface, zwlr_gamma_control_manager_v1_interface.name)) mgr = wl_registry_bind(r, name, &zwlr_gamma_control_manager_v1_interface, 1);
    else if (!strcmp(iface, wl_output_interface.name)) add_output(wl_registry_bind(r, name, &wl_output_interface, 1));
}
static void on_remove(void *d, struct wl_registry *r, uint32_t name) {}
static const struct wl_registry_listener rl = { on_global, on_remove };
static void on_sig(int s) { quit = 1; }

int main(int argc, char **argv) {
    target = argc > 1 ? atof(argv[1]) : 4000; if (target < 1000) target = 1000; if (target > 6500) target = 6500;
    prctl(1, SIGTERM);
    signal(SIGTERM, on_sig); signal(SIGINT, on_sig); signal(SIGHUP, on_sig);
    dpy = wl_display_connect(NULL); if (!dpy) { fprintf(stderr, "glory-gamma: no wayland display\n"); return 1; }
    reg = wl_display_get_registry(dpy); wl_registry_add_listener(reg, &rl, NULL);
    wl_display_roundtrip(dpy);
    if (!mgr) { fprintf(stderr, "glory-gamma: the compositor has no wlr-gamma-control\n"); return 1; }
    // outputs seen before the manager existed
    for (struct out *o = outs; o; o = o->next) if (!o->ctl) { o->ctl = zwlr_gamma_control_manager_v1_get_gamma_control(mgr, o->wl); zwlr_gamma_control_v1_add_listener(o->ctl, &cl, o); }
    wl_display_roundtrip(dpy);
    puts("ready"); fflush(stdout);
    double goal = target;
    for (;;) {
        // fade: ~60 ms steps towards the goal (2 s in, 1 s out)
        if (quit) goal = 6500;
        if (fabs(cur - goal) > 1) { cur += (goal - cur) * (quit ? 0.35 : 0.12); if (fabs(cur - goal) < 8) cur = goal; applyall(); }
        else if (quit) break;
        wl_display_flush(dpy);
        struct pollfd p = { wl_display_get_fd(dpy), POLLIN, 0 };
        while (wl_display_prepare_read(dpy) != 0) wl_display_dispatch_pending(dpy);
        wl_display_flush(dpy);
        if (poll(&p, 1, 60) > 0) wl_display_read_events(dpy); else wl_display_cancel_read(dpy);
        wl_display_dispatch_pending(dpy);
    }
    for (struct out *o = outs; o; o = o->next) if (o->ctl) zwlr_gamma_control_v1_destroy(o->ctl);
    wl_display_roundtrip(dpy);
    return 0;
}
