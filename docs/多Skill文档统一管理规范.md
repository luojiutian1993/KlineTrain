# KlineTrain 多 Skill 文档统一管理规范

> **文档版本**: v1.0
> **创建日期**: 2026-06-05
> **维护人**: Lin
> **适用范围**: KlineTrain 项目所有 AI 协作 Skill 与人工开发的文档产出

---

## 一、问题背景

### 1.1 现状

项目当前使用多种 AI 协作 Skill 协助开发与文档生成（`feature-evolution` / `feature-tech-design` / `feature-task-planning` / `feature-implementation` / `bugfix-workflow` / `product-manager` 等），不同 Skill 在文档生成时存在以下不一致：

| 不一致项 | 影响 | 示例 |
|---------|------|------|
| **存放位置** | 文档散落，难以检索 | 需求文档有时在 `docs/`，有时在 `docs/features/xxx/`，有时在 `docs/superpowers/requirements/` |
| **命名格式** | 难以批量处理 | 同一类文档出现 `xxx需求.md`、`xxx_需求.md`、`xxx-需求.md`、`xxx.md` 等多种命名 |
| **需求登记** | 需求追踪断裂 | 多份功能文档完成开发后未在 `需求总览.md` 登记（v1.12.0 缺失 28 条） |
| **CR 与 Bug 文档** | 父需求断裂 | CR-001~CR-004 没有父需求条目，Bug 修复没有归属 |
| **版本管理** | 无法追溯 | 部分文档缺版本号、最后更新日期、负责人 |

### 1.2 根因

- 多个 Skill 各自维护文档生成模板，没有共享的"项目级文档规范"
- 文档产出后没有强制"自动登记"机制
- 没有 CI/手动检查机制保证文档规范执行

---

## 二、统一规范

### 2.1 文档唯一入口矩阵

| 文档类型 | 唯一存放位置 | 唯一命名格式 | 唯一登记入口 |
|---------|------------|------------|------------|
| **需求总览** | `docs/project/需求总览.md` | 固定文件名 | 本文 |
| **功能需求** | `docs/features/<模块>/<功能名>需求.md` | `<功能名>需求.md` | `需求总览.md` REQ 条目 |
| **技术方案** | `docs/features/<模块>/<功能名>_技术方案.md` | `<功能名>_技术方案.md` | REQ 文档"相关文件" |
| **任务规划** | `docs/features/<模块>/<功能名>_任务规划.md` | `<功能名>_任务规划.md` | REQ 文档"相关文件" |
| **变更任务（CR）** | `docs/features/<模块>/<功能名>_变更任务_CR-NNN.md` | `<功能名>_变更任务_CR-NNN.md` | REQ 文档"变更记录" |
| **Bug 修复** | `docs/Bug修复文档/YYYYMMDD-<bug标题>.md` | `YYYYMMDD-<bug标题>.md` | 父 REQ 文档"关联 Bug" |
| **开发记录** | `docs/开发记录/<功能名>开发记录.md` | `<功能名>开发记录.md` | 父 REQ 文档"完成报告" |
| **项目级文档** | `docs/project/*.md` | 固定文件名 | - |
| **功能总览** | `docs/features/功能详细说明文档.md` | 固定文件名 | - |

### 2.2 命名强制规范

#### 2.2.1 文件名

| 类型 | 规则 | 示例 |
|------|------|------|
| 需求文档 | `<功能名>需求.md` 或 `<功能名>需求文档.md` | `实战页面UI美化优化需求.md` |
| 技术方案 | `<功能名>_技术方案.md` | `实战页面UI美化优化_技术方案.md` |
| 任务规划 | `<功能名>_任务规划.md` | `实战页面UI美化优化_任务规划.md` |
| 变更任务 | `<功能名>_变更任务_CR-NNN.md` | `实战页面UI美化优化_变更任务_CR-001.md` |
| Bug 修复 | `YYYYMMDD-HHMM-<标题>.md` | `20260605-1430-CR-004-综合修复.md` |
| 开发记录 | `<功能名>开发记录.md` 或 `<功能名>_完成报告.md` | `实战页面UI美化优化_完成报告.md` |

#### 2.2.2 文档头部（强制）

每份文档必须包含：

```markdown
# <文档标题>

> **文档版本**: v<X.Y.Z>
> **创建日期**: YYYY-MM-DD
> **最后更新**: YYYY-MM-DD
> **维护人**: <姓名>
> **状态**: 📝 草稿 / ✅ 完成 / ⏳ 进行中 / ❌ 废弃
> **关联 REQ**: REQ-XXX（如适用）
```

### 2.3 需求登记规范

#### 2.3.1 REQ 编号规则

| 段 | 规则 | 示例 |
|----|------|------|
| 前缀 | 固定 `REQ-` | REQ- |
| 编号 | 三位数字，从 001 顺序递增 | 001, 002, ..., 051 |
| 子项 | `REQ-NNN-X`（X为字母或数字） | REQ-049-Bug1 |

#### 2.3.2 REQ 生命周期

```
[草稿] → [已定稿] → [开发中] → [已完成] → [已归档]
   ↓         ↓          ↓          ↓
 📝 需求     📐 技术    🔨 实现    ✅ 上线
   文档       方案       任务       报告
```

#### 2.3.3 REQ 登记时机

| 时机 | 动作 | 责任人 |
|------|------|--------|
| 创建需求文档 | 在 `需求总览.md` "待实现需求"表中新增条目，状态 `📝 草稿` | Skill: feature-requirements-clarification |
| 完成需求定稿 | 状态改为 `📐 已定稿` | Skill: feature-tech-design |
| 启动开发 | 状态改为 `🔨 开发中` | Skill: feature-task-planning |
| 开发完成 | 状态改为 `✅ 完成`，移到 "已完成需求"表 | Skill: feature-implementation |
| 发现 Bug | 在父 REQ 下新增子条目 `REQ-NNN-BugX` | Skill: bugfix-workflow |
| 提 CR | 在父 REQ 下新增子条目 `REQ-NNN-CR-XXX` | Skill: feature-evolution |

---

## 三、Skill 集成规范

### 3.1 各 Skill 必须遵守的统一约定

| Skill | 文档产出位置 | 必须登记到 | 必须调用 |
|-------|------------|----------|---------|
| **feature-requirements-clarification** | `docs/features/<模块>/<功能名>需求.md` | `需求总览.md` | 需求澄清后立即登记 |
| **feature-tech-design** | `docs/features/<模块>/<功能名>_技术方案.md` | 父 REQ 文档 | 技术方案完成时回链 |
| **feature-task-planning** | `docs/features/<模块>/<功能名>_任务规划.md` | 父 REQ 文档 | 任务规划完成时回链 |
| **feature-implementation** | `docs/开发记录/<功能名>_完成报告.md` | 父 REQ 文档 | 完成后更新 REQ 状态为 `✅` |
| **feature-evolution** | `docs/features/<模块>/<功能名>_变更任务_CR-NNN.md` | 父 REQ 文档 | 新增 CR 子条目 |
| **bugfix-workflow** | `docs/Bug修复文档/YYYYMMDD-HHMM-<标题>.md` | 父 REQ 文档 | 新增 Bug 子条目 |
| **product-manager** | 不直接产出，归并到 `需求总览.md` | `需求总览.md` | 评审后更新需求状态 |
| **systematic-debugging** | 同 bugfix-workflow | 父 REQ 文档 | - |
| **project-initialization** | 创建 `docs/project/` 下的项目级文档 | - | - |
| **doc-coauthoring** | 严格遵循本文规范 | - | - |

### 3.2 Skill 调用链与文档自动生成

```
用户提出需求
    ↓
[feature-requirements-clarification]
    → 创建 docs/features/<模块>/<功能名>需求.md
    → 在 需求总览.md "待实现需求" 新增 REQ-NNN 条目（📝 草稿）
    ↓
用户确认需求
    ↓
[feature-tech-design]
    → 创建 docs/features/<模块>/<功能名>_技术方案.md
    → 在 需求文档 中"相关文件"添加链接
    → 更新 需求总览.md 状态为（📐 已定稿）
    ↓
[feature-task-planning]
    → 创建 docs/features/<模块>/<功能名>_任务规划.md
    → 在 需求文档 中"相关文件"添加链接
    → 更新 需求总览.md 状态为（🔨 开发中）
    ↓
[feature-implementation]
    → 创建 docs/开发记录/<功能名>_完成报告.md
    → 在 需求文档 中"完成报告"添加链接
    → 更新 需求总览.md 状态为（✅ 完成），移入"已完成需求"
    ↓
    ── 任何阶段发现问题 ──
    ↓
[bugfix-workflow] / [feature-evolution]
    → 创建 docs/Bug修复文档/...md 或 docs/features/.../..._变更任务_CR-NNN.md
    → 在 父 REQ 文档 中新增子条目 REQ-NNN-BugX 或 REQ-NNN-CR-XXX
```

---

## 四、执行机制

### 4.1 强制约束

| 约束 | 实施方式 | 失败处理 |
|------|---------|---------|
| **文档位置** | Skill 在写入前先检查目标路径是否在规范矩阵中 | 不在则警告并停止 |
| **命名格式** | Skill 读取本文档 §2.2 规范，按规则生成文件名 | 不符合则警告并停止 |
| **REQ 登记** | 每次创建需求/CR/Bug 文档时自动调用登记脚本 | 未登记则不允许继续 |
| **文档头部** | 模板化生成，统一通过 `scripts/new_doc.sh` 创建 | 缺失字段警告 |

### 4.2 辅助脚本

创建 `scripts/new_doc.sh` 统一文档创建入口：

```bash
#!/bin/bash
# 用法: ./scripts/new_doc.sh <类型> <模块> <功能名>
# 类型: requirement | tech_design | task_plan | cr | bug | dev_record

TYPE=$1
MODULE=$2
NAME=$3
DATE=$(date +%Y%m%d)
TIME=$(date +%H%M)

case $TYPE in
  requirement)
    PATH="docs/features/${MODULE}/${NAME}需求.md"
    ;;
  tech_design)
    PATH="docs/features/${MODULE}/${NAME}_技术方案.md"
    ;;
  task_plan)
    PATH="docs/features/${MODULE}/${NAME}_任务规划.md"
    ;;
  cr)
    CR_NUM=$4
    PATH="docs/features/${MODULE}/${NAME}_变更任务_CR-${CR_NUM}.md"
    ;;
  bug)
    PATH="docs/Bug修复文档/${DATE}-${TIME}-${NAME}.md"
    ;;
  dev_record)
    PATH="docs/开发记录/${NAME}开发记录.md"
    ;;
esac

# 创建文档骨架（含强制头部）
cat > "$PATH" <<EOF
# $(basename $PATH .md)

> **文档版本**: v0.1
> **创建日期**: $(date +%Y-%m-%d)
> **最后更新**: $(date +%Y-%m-%d)
> **维护人**: Lin
> **状态**: 📝 草稿
> **关联 REQ**: TODO

---

EOF

echo "✅ 已创建: $PATH"
echo "📝 请记得在 docs/project/需求总览.md 登记 REQ"
```

### 4.3 定期检查清单（每月/每季度）

- [ ] `docs/features/` 下所有文档都有 REQ 关联
- [ ] `docs/Bug修复文档/` 下所有文档都关联到父 REQ
- [ ] `需求总览.md` 与实际 `docs/features/` 文档一致（无遗漏）
- [ ] 没有重复的需求汇总/总览文档
- [ ] 所有文档都有版本号和最后更新日期
- [ ] 废弃文档已添加 `⚠️ DEPRECATED` 标记

---

## 五、违规处理流程

当发现文档不符合规范时：

```
1. 项目经理/架构师 角色 Skill 检测到不规范文档
   ↓
2. 输出"文档规范违规报告"，列出违规项
   ↓
3. 要求对应 Skill / 开发者修复
   ↓
4. 修复方式：
   - 重命名文件（按 §2.2 规范）
   - 移动文件（按 §2.1 位置）
   - 补充缺失的文档头部字段
   - 在 需求总览.md 补全 REQ 登记
   ↓
5. 修复完成后，更新 需求总览.md 版本号
```

---

## 六、附录

### 6.1 相关文档

- [需求总览.md](file:///Users/lin/dev/KlineTrain/docs/project/需求总览.md) - 项目唯一需求登记入口
- [文档管理规范v2.md](file:///Users/lin/dev/KlineTrain/docs/文档管理规范v2.md) - 既有文档管理规范
- [AI辅助开发方案.md](file:///Users/lin/dev/KlineTrain/docs/AI辅助开发方案.md) - AI 协作开发总纲
- [Skills说明管理文档.md](file:///Users/lin/dev/KlineTrain/docs/Skills说明管理文档.md) - Skill 说明

### 6.2 版本历史

| 版本 | 日期 | 变更 | 作者 |
|------|------|------|------|
| v1.0 | 2026-06-05 | 初始版本，定义多 Skill 统一管理规范 | Lin |

---

**严格执行本文档是项目文档一致性的基础保障。**
