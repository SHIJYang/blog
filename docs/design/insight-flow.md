# 闪光点（memory_insight）功能全景

> 整理：2026-11-01 ｜ 依据：backend 源码逐行核对（MemoryInsightService / MemoryCoreService / MemoryAutoCondenseService / MemoryVectorService / IdeaService）
> 一句话：**闪光点 = 一条记忆的「一句话知识点」，AI 在凝聚时自动提炼（也可手动加），每条独立向量化，是后续对话精确召回的最小单元，并可一键升级为念生的想法。**

---

## 1. 它是什么

| 项 | 说明 |
|---|---|
| 表 | `memory_insight`（含 HNSW 向量索引 `idx_insight_hnsw`） |
| 内容 | 一句独立的、具体的、值得记住的点（AI 提炼 ≤5 条/记忆，每条 ≤40 字；用户手输 ≤200 字） |
| source | 1 = AI 自动提炼（重凝聚时会被替换）／ 2 = 用户手动添加（永久保留） |
| 向量 | 每条独立调 SiliconFlow bge-m3 embed 后入库（`::vector` 专用 SQL，红线） |
| 展示 | 记忆详情页「闪光点」区（AI 标 ✨ / 用户标 ☝，Flutter 已实现） |

## 2. AI 什么时候自动提炼（触发点只有一个）

**凝聚（condense）完成时**——无论手动还是自动：

```
对话/照片 → 凝聚成日记（condense）
              ├─ 手动：详情页「凝聚日记」/「凝聚并发布」
              └─ 自动：MemoryAutoCondenseService（@Scheduled 每 30s 扫描）
                       「对话中(status=2)」的记忆，最后一条消息冷场 ≥2 分钟
                       （memory.auto-condense-idle-minutes，单轮最多 5 条防 AI 打爆）
           ↓
   MemoryCoreService.condense 步骤 5b：
   memoryInsightService.generateForMemory(userId, memoryId, title, diary, conversation)
           ↓
   1) 删掉该记忆旧的 source=1（AI）闪光点 —— 用户手动的 source=2 保留
   2) AI 从「日记 + 对话」提炼 1~5 条（宁缺毋滥，没值得记的就输出空）
   3) 每条独立向量化入库
```

**不触发的情况**：`/memory/fragment` 的「一次成念」碎念（kind=2，创建即 `status=3`）不走 condense → **没有 AI 闪光点**（它本身就是一句话，符合设计）。对话被废弃、或从未凝聚的记忆也没有。

> 2026-12-07 更新：App 首页已改为「写一句，开启对话」（`/memory/chat/start` → `chat/send` → 凝聚），这类**文字记忆会走对话与凝聚，因此会正常产生 AI 闪光点**；只有 Vue 端仍在使用的 `/memory/fragment` 是一次成念、没有闪光点。

**重新凝聚**（再次对话后凝聚/自动浓缩）会重跑 generateForMemory：AI 旧条换新，手动条不动。

## 3. 闪光点被用来做什么

### 3.1 对话的「知识点级召回」（主要用途）
`MemoryVectorService.recall` 在每次发消息时做两路语义召回：
1. **记忆级**：`memory_embedding` 全文向量 topK
2. **知识点级**：`memory_insight` 向量 topK，**得分 +0.05 微抬**——因为一句话更精确，方便 AI「精确提起某一句」而不是泛泛想起某天

两路合并后还有情绪加成（当前情绪匹配 +0.25）与时序衰减重排，最终以「想起来了」召回提示返回客户端（Flutter 详情页已展示 relatedMemories）。封存(2)的记忆两条路都永不召回（Mapper + 部分索引双保险）。

### 3.2 一键升级为念生想法
`POST /api/idea/from-insight {insightId}`：
- **复制**（非引用）内容成一条新想法：state=seed、source=2、tags=insight.emotion、`source_insight_id` 仅留痕
- 闪光点本身不动；念生想法不回流拾光（两域边界）

## 4. 用户可做的操作（三端现状）

| 操作 | 后端 | Flutter(als) | Web 管理端 |
|---|---|---|---|
| 看（区分 AI/用户来源） | GET /memory/insights?memoryId= | ✅ ✨/☝ 图标区分 | ✅ |
| 手动加一条 | POST /memory/insight/add（自动向量化） | ✅ | ✅ |
| 删 | POST /memory/insight/delete | ✅ | ✅ |
| 升级为想法 | POST /idea/from-insight | ✅ | ✅ |
| 看到「AI 刚提炼完」的即时提示 | ——（服务端行为） | ✅ 凝聚后刷新列表即见 | 同 |

## 5. 设计要点 / 边界（改代码前读）

1. **向量写入必须走 Mapper 专用 SQL**（`#{embedding}::vector`），直接 `insert(entity)` 会静默丢向量 → 该条永久召回失效（Mapper 注释红线的出处）。
2. **宁缺毋滥**：提炼 prompt 明确「不要流水账/不复述/没值得记的输出空」——宁少不凑数。
3. **AI 条可替换、用户条神圣**：重凝聚只清 source=1。
4. **提炼失败静默降级**：AI 挂了只 log.warn，凝聚主流程不回滚（闪光点是增益不是依赖）。
5. **独立成句才独立成向量**：这是「精确提起某一句」的产品价值，别把多条合并展示后当成一条存。

## 6. 已知小缺口（可做可不做）

- 详情页没有「这些是 AI 在你凝聚后自动记下的」的说明文案，第一次见的用户可能困惑来源 → 可加一行 labelSmall 说明（iOS 人文案层面，非缺陷）。
- 碎念没有 AI 闪光点（by design）；若未来想给长碎念也提炼，走「重凝聚」路径即可，不必新开逻辑。
