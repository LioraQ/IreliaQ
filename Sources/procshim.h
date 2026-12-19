#ifndef PROCSHIM_H
#define PROCSHIM_H
#include <libproc.h>
#include <sys/proc_info.h>
#include <sys/resource.h>
#include <unistd.h>
#include <string.h>

static inline int nsb_list_pids(pid_t *buffer, int capacity) {
    int bytes = proc_listpids(PROC_ALL_PIDS, 0, buffer, capacity * (int)sizeof(pid_t));
    if (bytes <= 0) return 0;
    return bytes / (int)sizeof(pid_t);
}

static inline int nsb_proc_name(pid_t pid, char *buffer, int size) {
    return proc_name(pid, buffer, (uint32_t)size);
}

// 返回进程物理内存占用（bytes）；0 表示失败。
static inline unsigned long long nsb_proc_memory(pid_t pid) {
    struct rusage_info_v4 info;
    memset(&info, 0, sizeof(info));
    int ret = proc_pid_rusage(pid, RUSAGE_INFO_V4, (rusage_info_t *)&info);
    if (ret != 0) return 0;
    return info.ri_phys_footprint;
}

// 返回进程可执行文件路径（bundle 用），失败返回 0
static inline int nsb_proc_path(pid_t pid, char *buffer, int size) {
    return proc_pidpath(pid, buffer, (uint32_t)size);
}
#endif
