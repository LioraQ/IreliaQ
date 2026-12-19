// nsbtemp — 读取 Apple Silicon 主要温度传感器
// 输出每行: KEY<TAB>温度<TAB>中文说明
// 读取 AppleSMC 需要 root；为免每次输密码，安装时配了 sudoers 白名单。
#include <stdio.h>
#include <string.h>
#include <IOKit/IOKitLib.h>

typedef struct { char major, minor, build; char reserved[1]; uint16_t release; } Vers;
typedef struct { uint16_t version, length; uint32_t cpuPLimit, gpuPLimit, memPLimit; } PLimit;
typedef struct { uint32_t dataSize, dataType; char dataAttributes; } KeyInfo;
typedef struct {
    uint32_t key; Vers vers; PLimit pLimit; KeyInfo keyInfo;
    char result, status, data8; uint32_t data32; unsigned char bytes[32];
} KD;

static io_connect_t conn;
static const uint32_t KIDX = 2;

static uint32_t KC(const char *k) {
    return ((uint32_t)(unsigned char)k[0] << 24) | ((uint32_t)(unsigned char)k[1] << 16) |
           ((uint32_t)(unsigned char)k[2] << 8) | (uint32_t)(unsigned char)k[3];
}

static int keyinfo(uint32_t key, KD *out) {
    KD in; memset(&in, 0, sizeof in); memset(out, 0, sizeof *out);
    in.key = key; in.data8 = 9;
    size_t os = sizeof *out;
    if (IOConnectCallStructMethod(conn, KIDX, &in, sizeof in, out, &os) != kIOReturnSuccess) return -1;
    if (out->result != 0 || out->keyInfo.dataSize == 0) return -1;
    return 0;
}

static int readbytes(uint32_t key, uint32_t sz, KD *out) {
    KD in, o2; memset(&in, 0, sizeof in); memset(&o2, 0, sizeof o2);
    in.key = key; in.data8 = 5; in.keyInfo.dataSize = sz;
    size_t os = sizeof o2;
    if (IOConnectCallStructMethod(conn, KIDX, &in, sizeof in, &o2, &os) != kIOReturnSuccess) return -1;
    if (o2.result != 0) return -1;
    memcpy(out->bytes, o2.bytes, 32);
    return 0;
}

static int readTemp(const char *name, double *val) {
    uint32_t key = KC(name);
    KD info;
    if (keyinfo(key, &info) != 0) return -1;
    uint32_t tp = info.keyInfo.dataType;
    char t[5]; t[0] = tp >> 24; t[1] = tp >> 16; t[2] = tp >> 8; t[3] = tp; t[4] = 0;
    KD v;
    if (readbytes(key, info.keyInfo.dataSize, &v) != 0) return -1;

    if (strncmp(t, "flt", 3) == 0) {
        float f; memcpy(&f, v.bytes, 4);
        if (f > -30 && f < 130) { *val = f; return 0; }
        return -1;
    }
    if (strncmp(t, "sp78", 4) == 0) {
        int16_t raw; memcpy(&raw, v.bytes, 2);
        double d = (double)raw / 256.0;
        if (d > -30 && d < 130) { *val = d; return 0; }
    }
    return -1;
}

static int listAll(void) {
    uint32_t cnt = 0;
    KD o;
    if (keyinfo(KC("#KEY"), &o) == 0 && readbytes(KC("#KEY"), o.keyInfo.dataSize, &o) == 0)
        cnt = *(uint32_t *)o.bytes;
    for (uint32_t i = 0; i < cnt; i++) {
        KD in, out; memset(&in, 0, sizeof in); memset(&out, 0, sizeof out);
        in.data8 = 8; in.data32 = i;
        size_t os = sizeof out;
        if (IOConnectCallStructMethod(conn, KIDX, &in, sizeof in, &out, &os) != kIOReturnSuccess) continue;
        if (out.result != 0 || out.keyInfo.dataSize != 4) continue;
        uint32_t tp = out.keyInfo.dataType;
        char t[5]; t[0] = tp >> 24; t[1] = tp >> 16; t[2] = tp >> 8; t[3] = tp; t[4] = 0;
        if (strncmp(t, "flt", 3) != 0) continue;
        KD v; if (readbytes(out.key, 4, &v) != 0) continue;
        float f; memcpy(&f, v.bytes, 4);
        if (f < 0 || f > 125) continue;
        char name[5]; name[0] = out.key >> 24; name[1] = out.key >> 16; name[2] = out.key >> 8  ; name[3] = out.key; name[4] = 0;
        printf("%s\t%.1f\n", name, f);
    }
    return 0;
}

int main(int argc, char **argv) {
    io_service_t svc = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"));
    if (!svc) { fprintf(stderr, "no AppleSMC\n"); return 2; }
    if (IOServiceOpen(svc, mach_task_self(), 0, &conn) != kIOReturnSuccess) { fprintf(stderr, "open fail\n"); return 2; }
    if (argc > 1 && strcmp(argv[1], "--list") == 0) { int r = listAll(); IOServiceClose(conn); return r; }

    struct { const char *key; const char *label; } probes[] = {
        {"Tc0a", "CPU 核心"},   {"Tc0b", "CPU 核心"},   {"Tc0x", "CPU 核心簇"},
        {"Tc0z", "CPU 核心簇"}, {"Tp01", "CPU 核心"},   {"Tp05", "CPU 核心"},
        {"Tp09", "CPU 能效核"}, {"Tp0P", "CPU 性能核"},
        {"Tg0b", "GPU"},        {"Tg0d", "GPU"},        {"Tg0f", "GPU"},
        {"Tg0j", "GPU核心"},    {"TG0D", "GPU 核心"},
        {"Tg0K", "GPU"},        {"Tg0L", "GPU"},        {"Tg0P", "GPU"},
        {"Tg0T", "GPU"},        {"Tg0U", "GPU"},        {"Tg0X", "GPU"},
        {"Tg0g", "GPU"},        {"Tg0v", "GPU"},        {"Tg1b", "GPU"},
        {"TB0T", "电池"},       {"TB1T", "电池"},       {"TB2T", "电池"},
        {"TW0P", "Wi-Fi"},      {"Ts0P", "机身附近"},   {"Ts0S", "机身附近"},
        {"TC0P", "CPU 附近"},   {"Tm0P", "内存附近"},   {"TH0P", "硬盘附近"},
        {"Tc1a", "CPU 核心"},   {"Tc1b", "CPU 核心"},
    };

    int found = 0;
    for (size_t i = 0; i < sizeof(probes) / sizeof(probes[0]); i++) {
        double v;
        if (readTemp(probes[i].key, &v) == 0) {
            printf("%s\t%.1f\t%s\n", probes[i].key, v, probes[i].label);
            found++;
        }
    }
    IOServiceClose(conn);
    if (found == 0) { fprintf(stderr, "no sensor\n"); return 1; }
    return 0;
}
