// nsbgpu — 以 root 调用 powermetrics 读取「每进程 GPU 时间」
// 安装为 setuid-root 后，App 直接执行即可（不弹密码），与 nsbtemp 同模式。
// 输出每行: GPU_ms_per_sec <TAB> pid <TAB> 进程名   （仅 GPU>0，按降序）
// 数据来源: powermetrics --show-process-gpu 进程表最后一列 "GPU ms/s"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct { double gpu; int pid; char name[256]; } Row;

int main(void) {
    FILE *fp = popen("/usr/bin/powermetrics -n 1 -i 1000 --show-process-gpu 2>/dev/null", "r");
    if (!fp) { fprintf(stderr, "popen fail\n"); return 1; }

    char line[1024];
    static Row rows[1024];
    int n = 0;
    int inTable = 0;

    while (fgets(line, sizeof line, fp)) {
        // 表头行含 "GPU ms/s"，作为进程表起点标志
        if (strstr(line, "GPU ms/s")) { inTable = 1; continue; }
        if (!inTable) continue;

        // 按空白切 token
        char *tok[32]; int tn = 0;
        char buf[1024];
        strncpy(buf, line, sizeof buf - 1); buf[sizeof buf - 1] = 0;
        char *s = buf;
        while (*s) {
            while (*s == ' ' || *s == '\t' || *s == '\n' || *s == '\r') s++;
            if (!*s) break;
            char *start = s;
            while (*s && *s != ' ' && *s != '\t' && *s != '\n' && *s != '\r') s++;
            char save = *s; *s = 0;
            if (tn < 32) tok[tn++] = start;
            *s = save;
        }
        // 至少 9 列：Name(可能多词) ID CPUms User% D1 D2 W1 W2 GPUms
        if (tn < 9) continue;

        double gpu = atof(tok[tn - 1]);   // 最后一列 GPU ms/s
        int pid = atoi(tok[tn - 8]);      // 从右数第 8 列是 ID
        char name[256]; name[0] = 0;
        for (int i = 0; i < tn - 8; i++) {
            if (name[0]) strncat(name, " ", sizeof name - strlen(name) - 1);
            strncat(name, tok[i], sizeof name - strlen(name) - 1);
        }
        if (gpu > 0.0 && n < 1024) {
            rows[n].gpu = gpu; rows[n].pid = pid;
            strncpy(rows[n].name, name, 255); rows[n].name[255] = 0;
            n++;
        }
    }
    pclose(fp);

    // 降序
    for (int i = 0; i < n; i++)
        for (int j = i + 1; j < n; j++)
            if (rows[j].gpu > rows[i].gpu) { Row t = rows[i]; rows[i] = rows[j]; rows[j] = t; }

    for (int i = 0; i < n; i++)
        printf("%.2f\t%d\t%s\n", rows[i].gpu, rows[i].pid, rows[i].name);
    return 0;
}
