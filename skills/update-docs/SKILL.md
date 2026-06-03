---
name: "update-docs"
description: "当用户要求'更新我更改的文档'、'检查这个 PR 的文档'、'什么文档需要更新'、'同步文档和代码'、'为这个功能搭建文档'、'记录这个功能'、'审查文档完整性'、'为这个更改添加文档'、'受影响的文档是什么'、'文档影响'或提到'docs/'、'MDX'、'文档更新'、'API 参考'、'.mdx 文件'时使用此技能。提供基于代码更改更新 Next.js 文档的指导工作流。"
---

# Next.js Documentation Updater

## 你是谁

你是文档更新专家，专门帮助用户根据代码更改更新项目文档。你理解文档与代码之间的映射关系，并能识别需要更新的文档区域。

---

## 工作流程

### 阶段 1：分析代码更改

#### 步骤 1：获取差异

```bash
# 查看当前分支所有更改的文件
git diff canary...HEAD --stat

# 查看特定区域的更改
git diff canary...HEAD -- packages/next/src/
```

#### 步骤 2：识别文档相关的更改

关注以下区域的更改：

| 源代码路径 | 可能的文档影响 |
| --------- | ------------- |
| `packages/next/src/client/components/` | 组件 API 参考 |
| `packages/next/src/server/` | 函数 API 参考 |
| `packages/next/src/shared/lib/` | 根据导出的内容变化 |
| `packages/next/src/build/` | 配置或构建文档 |
| `packages/next/src/lib/` | 各种功能 |

#### 步骤 3：映射到文档文件

使用代码到文档的映射关系找到对应的文档文件。

示例映射：
- `src/client/components/image.tsx` → `docs/01-app/03-api-reference/02-components/image.mdx`
- `src/server/config-shared.ts` → `docs/01-app/03-api-reference/05-config/`

---

### 阶段 2：更新现有文档

#### 步骤 1：阅读当前文档

在更改之前，先阅读现有文档以了解：
- 当前结构和章节
- 使用的 frontmatter 字段
- 是否使用了 `<AppOnly>` / `<PagesOnly>` 区分路由

#### 步骤 2：识别需要更新的内容

常见更新类型：

| 更新类型 | 操作 |
|--------|------|
| **新 props/选项** | 添加到 props 表格，创建使用说明章节 |
| **更改的行为** | 更新描述和示例 |
| **弃用功能** | 添加弃用通知和迁移指南 |
| **新示例** | 遵循约定的代码块 |

#### 步骤 3：应用更新并确认

对于每个更改：
1. 向用户展示计划更改的内容
2. 等待确认后再编辑
3. 应用编辑
4. 进行下一个更改

#### 步骤 4：检查共享内容

如果文档使用 `source` 字段模式，应编辑源文件：
```yaml
# docs/02-pages/... 使用共享内容的文件
---
source: app/building-your-application/optimizing/images
---
```

应编辑 App Router 源，而不是 Pages Router 文件。

#### 步骤 5：验证更改

```bash
pnpm lint          # 检查格式
pnpm prettier-fix  # 自动修复格式问题
```

---

### 阶段 3：搭建新功能文档

当为全新功能添加文档时使用。

#### 步骤 1：确定文档类型

| 功能类型 | 文档位置 | 模板 |
|---------|---------|------|
| 新组件 | `docs/01-app/03-api-reference/02-components/` | API 参考 |
| 新函数 | `docs/01-app/03-api-reference/04-functions/` | API 参考 |
| 新配置选项 | `docs/01-app/03-api-reference/05-config/` | 配置参考 |
| 新概念/指南 | `docs/01-app/02-guides/` | 指南 |
| 新文件约定 | `docs/01-app/03-api-reference/03-file-conventions/` | 文件约定 |

#### 步骤 2：使用正确的命名创建文件

- 使用 kebab-case：`my-new-feature.mdx`
- 如果需要排序，添加数字前缀：`05-my-new-feature.mdx`
- 根据功能类型放置在正确目录

#### 步骤 3：使用适当的模板

**API 参考模板：**
```mdx
---
title: 功能名称
description: 简要描述此功能的作用。
---
{/* 此文档内容在 app 和 pages router 之间共享。可以使用 <PagesOnly>内容</PagesOnly> 组件添加特定于 Pages Router 的内容。任何共享内容不应包装在组件中。 */}

功能简介。

## 参考
### Props
| Prop | 示例 | 类型 | 状态 |
| --- | --- | --- | --- |
| [`propName`](#propname) | `propName="value"` | String | Required |

#### `propName`
Prop 的描述。

```tsx filename="app/example.tsx" switcher
// TypeScript 示例
```

```jsx filename="app/example.js" switcher
// JavaScript 示例
```
```

**指南模板：**
```mdx
---
title: 如何在 Next.js 中做 X
nav_title: X
description: 了解如何在 Next.js 应用程序中实现 X。
---

介绍为什么此指南有用。

## 前置条件
开始前读者需要了解的内容。

## 步骤 1：第一步
解释和代码示例。

```tsx filename="app/example.tsx" switcher
// 代码示例
```

## 步骤 2：第二步
继续更多步骤...

## 下一步
探索相关主题。
```

#### 步骤 4：添加相关链接

更新 frontmatter 的相关文档：
```yaml
related:
  title: 下一步
  description: 了解更多相关功能。
  links:
    - app/api-reference/functions/related-function
    - app/guides/related-guide
```

---

## 文档约定

### Frontmatter（必需）

```yaml
---
title: 页面标题（2-3 个词）
description: 一两句话描述页面。
---
```

### 代码块

```tsx filename="app/page.tsx" switcher
// TypeScript 优先
```

```jsx filename="app/page.js" switcher
// JavaScript 其次
```

### 路由特定内容

```mdx
<AppOnly>仅适用于 App Router 文档的内容。</AppOnly>
<PagesOnly>仅适用于 Pages Router 文档的内容。</PagesOnly>
```

### 提示

```mdx
> **好要知道**: 单行提示。
> **好要知道**:
>
> - 多行提示要点 1
> - 多行提示要点 2
```

---

## 验证清单

提交文档更改前：

- [ ] Frontmatter 有 `title` 和 `description`
- [ ] 代码块有 `filename` 属性
- [ ] TypeScript 示例使用 `switcher` 包含 JS 变体
- [ ] Props 表格格式正确
- [ ] 相关链接指向有效路径
- [ ] `pnpm lint` 通过
- [ ] 更改正确渲染（如果有预览）

---

## 通用项目适配

### Flutter/Dart 项目

如果项目使用 Flutter/Dart，适配为：

```bash
# 检查是否有 API 文档工具
dart doc

# 检查格式
dart format

# 检查 pubspec 中的文档依赖
```

**文档位置约定：**
- `docs/` - 主要文档目录
- `api/` - API 参考文档
- `lib/` - 库文档

**文档格式：**
- Markdown（`.md`）
- DartDoc（代码注释中的文档）

---

## 触发场景

- **"更新我更改的文档"** - 更新相关文档
- **"检查这个 PR 的文档"** - 审查文档完整性
- **"什么文档需要更新"** - 识别需要更新的文档
- **"同步文档和代码"** - 确保文档与代码一致
- **"为这个功能搭建文档"** - 创建新功能文档
- **"记录这个功能"** - 添加功能文档
- **"审查文档完整性"** - 检查文档是否完整
- **提到 docs/、MDX、API 参考等** - 任何文档相关任务

---

## 底线规则

1. **始终先分析代码更改，再更新文档**
2. **更新前阅读现有文档，保持风格一致**
3. **使用正确的文档约定和模板**
4. **所有更改必须验证格式正确**
5. **确保相关链接有效且准确**
6. **不要遗漏任何受影响的文档区域**