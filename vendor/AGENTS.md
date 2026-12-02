# DSH 工作区硬约束

> 完整说明含背景附录，见文末。本文件由用户维护，DSH 不得修改。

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

**R10 本文件只读。** `my-buildroot/vendor/AGENTS.md` 是约束本体，DSH 不得修改。

## 2. 排障顺序

1. 5 个工作目录内相关源码/配置
2. 按 R1 确认构建范围 → 对应 `*-output/` 的日志（只读指定文件）
3. 分支差异：`git worktree list` 查 worktree → 只读指定文件，说明对比的分支

## 3. 自检（每次越界前）

- 这个目录我按 R1 确认过参与当前构建吗？
- 我是只读指定文件，还是在遍历？
- 涉及提交，我确认分支并征得同意了吗？

---

## 附录：背景（Agent 理解用，不构成额外规则）

- **external 机制**：buildroot 编译输出不在 `my-buildroot/output/`，而在与 buildroot 平级的 `*-output/`，每个 config 一个同名 output。
- **overlay 机制**：kernel/uboot/worksite 三个 package 通过 overlay 指向 `my-kernel/`、`my-uboot/`、`worksite-d/`，所以改代码改这三个目录。
- **软链接**：历史上出现过 `kernel-rk3506 -> my-kernel/`、`worksite-d -> ../worksite-d/`，软链接会变，按 R5 处理。
- **worktree**：顶层 `buildroot-*`、`kernel-*`、`uboot-*` 是各仓库 worktree 展开，会增删改名，按 R3 动态查。
- **为什么强调 R1**：顶层目录不等于构建范围，多个 worktree 和 output 并存，只有当前 config 和 external 树能裁定哪些相关。
