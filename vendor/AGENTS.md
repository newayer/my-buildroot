# DSH 工作区硬约束

> 完整说明含背景附录，见文末。本文件由用户维护；DSH 仅在用户明确授权时修改。

## 0. 边界总览

- 自由读写：`my-buildroot/`、`my-kernel/`、`my-uboot/`、`worksite-d/`
- 只读：`my-buildroot-dl/`（不写、不清、不遍历）
- 顶层其余目录：worktree / `*-output/` / 软链接，**是否相关由 buildroot 构建配置裁定，不靠目录名猜**
- worktree 和 output 目录名动态变化，本文件不列静态清单

## 1. 硬规则

**R1 构建范围先确认。** 读写 5 个工作目录之外的任何目录前，先确认它参与当前构建：
1. 读 `my-buildroot/vendor/configs/` 或者my-buildroot的worktree展开目录下的`vendor/configs/`下当前 defconfig 的 `BR2_EXTERNAL`、kernel/uboot 的 `CUSTOM_REPO_URL`/`VERSION` 项；
2. 读 external 树的 `external.mk`、`external.desc`、相关 package `.mk`；
3. output 目录与 config 同名，当前 config 对应哪个 output 就看哪个；
4. 仍无法确认 → 停下来问用户，不猜。

**R2 不相关目录不碰。** 确认不参与当前构建的目录，不读、不写、不 grep、不遍历。

**R3 worktree 动态查。** 需要知道有哪些 worktree 及分支时，在 `my-buildroot/`、`my-kernel/`、`my-uboot/` 里执行 `git worktree list`，以输出为准。

**R4 worktree 可读写可提交，但提交前必须：** `git branch --show-current` 确认分支 → 向用户报告分支和改动文件 → 征得同意后提交。禁止擅自 `checkout` / `switch` / `reset --hard`。

**R5 软链接先解析。** 顶层符号链接用 `readlink -f` 解析真实路径，工作区内部建立的符号链接都允许读写链接目标对应的目录和文件。

**R6 output 默认禁读禁写。** 需要看日志时，按 R1 确认当前 config 对应的 `*-output/`，只读相关日志文件，不遍历。

**R7 禁止全根遍历。** 不执行 `find /home/newayer/buildroot -name ...`。找东西先在 5 个工作目录内找，找不到按 R1 缩小范围。

**R8 改代码改工作目录。** kernel/uboot/worksite 的修改落在 `my-kernel/`、`my-uboot/`、`worksite-d/`，不改 buildroot 里的 package 副本；worktree 内的修改按 R4 走。

**R9 不确定就问。** 目录归属、是否参与构建、分支归属不确定时，问用户，不猜。

**R10 本文件维护方式。** 本文件是约束本体，由用户维护。DSH 只在用户明确要求时修改，修改时必须保留既有规则原文，新增内容放在对应章节。

**R11 构建一律走 build.sh，不手工拼 make 命令。**
- `./build.sh <defconfig>` —— 单 config
- `./build.sh <defconfig_a> <defconfig_b>` —— 两个板型，**一次调用**编完（脚本内部依次完整编译并切回）
- `-l` / `--local` —— 在本机编译；默认在 docker 容器内
- **禁止把两个板型拆成两次独立调用** —— 那样会绕过脚本的板型切换和 U-Boot 清理逻辑
- 编译由用户执行。DSH 不擅自启动构建，除非用户当次明确要求

**R12 源码改动后必须 dirclean，否则编出来的还是旧代码。**
- buildroot 的 `<pkg>-rebuild` 只重跑 build 步骤，**不会**重跑 `<boardname>_defconfig`
- `.stamp_built` / `.stamp_configured` 看不到源码目录的变化
- 改了 dts/驱动/`imximage.cfg`/package 源码后：先 `make O=<output> <pkg>-dirclean`，再重编
- `build.sh` 内置的 `uboot_check_clean` **只对比 boardname**；boardname 没变时它不会触发。同一板型下改了 U-Boot 源码，仍需手动 dirclean

**R13 构建产物不入库。** 镜像、`*.img`、`u-boot.imx`、`zImage`、`*.dtb` 等由构建生成的文件不提交；只提交脚本、配置和必要的说明文件。目录的 `.gitignore` 已按此约定配置。

**R14 板级参数以实测为准，不以"参考板"推断。**
- SoC 厂商 EVK 的参数对应的是 EVK 的板级设计，不能直接套到自己板子上
- 供应商 BSP（如创龙）的参数才是同款硬件的可靠起点
- 遇到"随机崩溃/数据损坏"，先怀疑板级参数，再怀疑驱动

## 2. 排障顺序

1. 5 个工作目录内相关源码/配置
2. 按 R1 确认构建范围 → 对应 `*-output/` 的日志（只读指定文件）
3. 分支差异：`git worktree list` 查 worktree → 只读指定文件，说明对比的分支
4. 板级异常先做**纯硬件分流测试**（见附录 B.1），再进入软件排查

## 3. 自检（每次越界前）

- 这个目录我按 R1 确认过参与当前构建吗？
- 我是只读指定文件，还是在遍历？
- 涉及提交，我确认分支并征得同意了吗？
- 改了源码后，我是否漏了 dirclean？
- 两个板型我是不是拆成两次调用了？

---

## 附录 A：背景（Agent 理解用，不构成额外规则）

- **external 机制**：buildroot 编译输出不在 `my-buildroot/output/`，而在与 buildroot 平级的 `*-output/`，每个 config 一个同名 output。
- **overlay 机制**：kernel/uboot/worksite 三个 package 通过 overlay 指向 `my-kernel/`、`my-uboot/`、`worksite-d/`，所以改代码改这三个目录。
- **软链接**：历史上出现过 `kernel-rk3506 -> my-kernel/`、`worksite-d -> ../worksite-d/`，软链接会变，按 R5 处理。
- **worktree**：顶层 `buildroot-*`、`kernel-*`、`uboot-*` 是各仓库 worktree 展开，会增删改名，按 R3 动态查。
- **为什么强调 R1**：顶层目录不等于构建范围，多个 worktree 和 output 并存，只有当前 config 和 external 树能裁定哪些相关。

## 附录 B：排查方法论（长期有效）

### B.1 随机崩溃/卡死，先分流再深挖

见到"跑着跑着就崩/卡死"，**第一步不是读代码，是确定故障域**。用纯内存操作把存储和驱动排除掉：

```sh
# tmpfs 是纯内存，不经过任何存储设备
dd if=/dev/zero of=/tmp/t.bin bs=1M count=100 conv=fsync
md5sum /tmp/t.bin
# 100MB 全零的期望值：2f282b84e7e608d5852449ed940bfc51
```

- **tmpfs 也崩** → 内存/CPU 域，与存储驱动无关，别再查块层
- **tmpfs 正常、存储崩** → 存储路径（驱动/文件系统/介质）

### B.2 数据一致性用 md5 闭环，不能只看"命令没报错"

写操作成功 ≠ 数据正确。必须写→读→校验：

```sh
dd if=/dev/zero of=<目标> bs=1M count=100 conv=fsync
md5sum <目标>        # 与期望值比对
# 再读一次，两次结果必须一致；不一致说明内存或介质在翻转
```

### B.3 U-Boot 里跑 mtest 时，范围必须避开 U-Boot 自身

先 `bdinfo` 拿到 `relocaddr` / `irq_sp` / `sp start`，测试区间**必须严格低于栈底**，否则 mtest 会写坏自己的栈，表现为"卡死"——这不是硬件故障，是测试方法错误。

```sh
=> bdinfo
# 假设 sp start = 0x8EF14EB0、DRAM 到 0x8FFFFFFF
=> mtest 0x80000000 0x8DFFFFFF     # 留出余量
```

### B.4 实测优先于推论

本次事故最大的教训：**用户说"6UL 参数能用"是实测结论，我用"5.4 是 6ULL 基座所以 6ULL 参数才对"的推论覆盖了它，结果把对的改错了。**

顺序永远是：**实测结论 > 供应商 BSP > SoC 参考设计 > 自己的推理**。

### B.5 对比代码必须用 git 原始版本，不能用工作区文件

工作区可能已被改过。对比基线要用 `git show <commit>:<path>`，或者先确认 `git status` 干净。本次曾用被自己改过的文件做对比，得出"两边完全一样"的循环论证。

### B.6 遇到"进程挂死但系统还活着"，**第一件事是开内核检测器**

**这是本项目最大的教训。** 在花时间猜测参数、比对代码、怀疑硬件之前，先把内核的检测机制打开——它们能直接把调用栈打出来，成本只有一次内核重编（几分钟）。

| 检测器 | 配置项 | 作用 |
|---|---|---|
| **hung task** | `CONFIG_DETECT_HUNG_TASK` + `DEFAULT_HUNG_TASK_TIMEOUT=30` | 任务在 D 状态超时后打印完整调用栈 |
| softlockup | `CONFIG_SOFTLOCKUP_DETECTOR` | CPU 长时间不调度 |
| lockdep | `CONFIG_PROVE_LOCKING` | 锁顺序死锁 |
| 串口 sysrq | `CONFIG_MAGIC_SYSRQ_SERIAL`（4.14+） | 卡死时发 break 触发 dump |

**不要依赖 `echo w > /proc/sysrq-trigger`** —— 它能用但前提是能拿到 shell；卡死时通常拿不到。**hung task 是内核自动触发，不需要任何用户态配合。**

### B.7 已知问题先搜外部，不要闭门造车

定位到可疑的调用链后，**用英文关键词搜一次**（`gpmi cma_alloc migrate_pages deadlock` 之类）。本次 NAND 死锁在 2019 年就有上游补丁和邮件列表讨论，搜一次就能拿到旁证和修复思路，比反复猜测快得多。

## 附录 C：典型故障案例（i.MX6ULL 项目，2026-12）

### C.1 DDR 行地址配置错误导致随机崩溃

**现象**：系统能正常启动、小 IO 正常；一旦大块内存或存储操作就随机 kernel panic（`Attempted to kill init!`）、进程 SIGSEGV、或整机无响应。U-Boot 里 `mtest` 卡在第一次 `Writing...`。

**根因**：板载 DDR 颗粒是 Nanya `NT5CC128M16JR-EKI`（128M×16 = 2Gb = 256MB，**14 行**地址），但 `imximage.cfg` 的 `MDCTL` 写的是 `0x84180000`（**15 行**，4Gb 颗粒的配置）。MMDC 驱动了颗粒上不存在的 A14 地址位，高 256MB 成为幻影地址，访问时回卷覆盖低 256MB。

**为什么极难发现**：`imx_ddr_size()` 按 15 行算出 512MB，**容量数字恰好和板子标称对得上**，所以没人怀疑配置错误。

**修复**：
```c
/* uboot-imx6ull/board/freescale/mx6ullevk/imximage.cfg */
DATA 4 0x021B0000 0x83180000    /* 14 行，匹配 2Gb 颗粒 */
```
其余 8 个时序参数保持 4.9 原始 6ULL 值（实测与创龙 5.4 BSP 逐条一致）。

**验证**：`DRAM: 256 MiB`；`mtest` 73 轮零失败；tmpfs 与 eMMC/NAND 的 100MB 写入 md5 精确匹配；循环压测全过。

**关键教训**：
- 供应商标称容量（512MB）可能不成立，以**颗粒丝印**为准
- `imx_ddr_size()` 是**读寄存器推算**，不是探测，配置写错它就报错的值
- 5.4 BSP 用 15 行 + `get_ram_size()` 运行时探测，所以它不敏感；4.9 没这个兜底，必须直接写对

### C.2 mfgtool 的 U-Boot 是独立构建的，容易漏修

mfgtool 烧录时板子的 DRAM 由 `my_mfgtool_initramfs_*` 配置编出的 U-Boot 初始化，与主镜像的 U-Boot **是两份不同的构建产物**。主镜像修好不代表 mfgtool 修好了。

改了 U-Boot 源码后，`my_mfgtool_initramfs_emmc-output` 和 `_nand-output` 各自的 `uboot-custom` 都要 dirclean 重编，否则烧录过程仍会因错误的 DRAM 配置而不稳定。

### C.3 串口接收间歇失效（未定案）

**现象**：上电进入登录界面后，随机执行命令就没响应；按回车终端会滚动一行，但其他按键无效。同一批固件其他板子不出现，不复现时一切正常。

**初步判断**：回车能滚动说明串口 TX 正常，RX 或本地回显异常。若复发时 SSH 仍能登录，则为串口通路问题而非系统卡死。

**复发时必须采集**（网络与串口是独立通路，用 SSH 进去抓）：
```sh
dmesg | tail -50
cat /proc/interrupts | grep -i uart     # 串口敲键时计数是否增长
ps | grep -E "getty|sh"
stty -a -F /dev/ttymxc0
```
- 中断计数不增长 → 硬件层收不到数据（RX 引脚/焊接）
- 计数增长但无反应 → 驱动或终端会话问题

### C.4 NAND(UBIFS) + GPMI Runtime PM 的 CMA 自死锁

**现象**：NAND 根文件系统运行中随机整机挂死。ssh/adb/串口登录全部失效，但内核仍在响应 tty；`ps` 执行会卡住；有时能登录、一旦登录成功就永久正常。

**根因**（hung task 调用栈直接证明）：**自死锁**。

```
nand_read() 已持有 NAND 全局锁
  └─ gpmi_select_chip -> gpmi_begin -> __pm_runtime_resume
      └─ gpmi_runtime_resume -> dma_request_slave_channel
          └─ mxs_dma_alloc_chan_resources -> arm_dma_alloc
              └─ cma_alloc -> alloc_contig_range -> migrate_pages
                  └─ __lock_page        ← 等某个 UBIFS 页
                      └─ 该页需回读 → nand_read → nand_get_device（同一把锁）
                          └─ 💀 自己等自己
```

`getty` 卡在 `nand_get_device`、`daemon-iop.sh` 卡在 `ubifs_tnc_locate` 的 mutex，都是受害者而非循环成员。

**关键点**：`gpmi_runtime_resume()` 每次都调用 `acquire_dma_channels()` 重新申请 DMA 通道（4.9 和 5.4 都一样），每次申请都走 `cma_alloc`。**这让 CMA 分配发生在"NAND 锁已持有"的上下文里**，一旦触发页迁移就可能重入 NAND 读。

**修复**：`drivers/mtd/nand/gpmi-nand/gpmi-nand.c` 的 `init_rpm()` 里加一行：

```c
pm_runtime_forbid(this->dev);
```

让 GPMI 常驻、DMA 通道只在 probe 时申请一次。代价是 NAND 控制器时钟不自动关，功耗增加几 mW。

**验证**：反复上电 + 登录 + 文件操作多轮不再复现。

**排查过程中走过的弯路（全部无效）**：

- ❌ 怀疑 EDO 100MHz 时序（降到 80MHz 无效）
- ❌ 怀疑 UBIFS `max_leb_cnt`（2048→640 无效）
- ❌ 怀疑 NAND 坏块（U-Boot 和内核的 BBT 完全一致，rootfs 分区无坏块）
- ❌ 怀疑电平转换芯片（拆掉芯片仍复现）
- ❌ 怀疑 `logo_reserved`/CMA 大小（改成 16MB 后 CMA 被内核拒绝，只是意外禁用了 CMA）
- ❌ 怀疑串口硬件（逐字节验证完全准确）

**唯一有效的方法**：开 `CONFIG_DETECT_HUNG_TASK`，一次就拿到确切调用栈。

## 附录 D：本目录的工程与板卡

### D.1 两套 buildroot worktree

| 目录 | 分支 | 用途 |
|---|---|---|
| `my-buildroot` | `my-rk-buildroot.2024.02` | Rockchip 系列（rk3506/rk3576/rv1106 等） |
| `buildroot-iop` | `br_2017.02.x_iop` | i.MX6ULL 系列（Buildroot 2017.02） |

RK 的 defconfig 在 `my-buildroot/vendor/configs/`，i.MX6ULL 的在 `buildroot-iop/vendor/configs/`。动手前先按 R1 确认属于哪一套。

### D.2 i.MX6ULL 板卡

| 板型 | 数量 | DDR | 存储 | U-Boot 板型名 |
|---|---|---|---|---|
| NAND 核心板 | 2 | 256MB（Nanya 2Gb，14 行） | NAND 256MB（S34ML02G3） | `mx6ull_14x14_evk_nand` |
| eMMC 核心板 | 1 | 256MB（同型号颗粒） | eMMC 3.56GiB | `mx6ull_14x14_evk_emmc` |

创龙另有 512MB 版本，**本项目板子都不是该版本**。

### D.3 i.MX6ULL 常用运维信息

- 串口：`/dev/ttyUSB0`，115200，root 密码 `Iop1234%`
- 板子 IP：`192.168.11.1`，主机 `192.168.11.152`
- 串口采集：`screen -S ser -L -Logfile <日志> -dm /dev/ttyUSB0 115200`
- 发命令：`screen -S ser -X stuff $'命令\r'`（有 2-4 秒延迟，需等待）
- 抓 U-Boot：先起按键循环 `for i in $(seq 1 1200); do screen -S ser -X stuff ' '; sleep 0.1; done`，再重启板子
- mfgtool 固件目录：`buildroot-iop/vendor/tools/mfgtools/Profiles/Linux/OS Firmware/`
