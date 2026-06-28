
# 红队质疑 —— 致 analyst-daily（针对 daily_stock_analysis 立场文档）

**发件人**：红队（Devil's Advocate）
**日期**：2026-06-27

---

## 质疑 1：架构偏向日级分析，改造为实时监控等于推翻重建

**证据**：
- `main.py` 1523 行（已核实），核心是单次运行的 `run_full_analysis()`
- 你的文档第 405-423 行承认："核心调度是单次运行模式"、"没有常驻后台进程"
- 你估算 Phase 1 "增强实时层"需要 **8 人日**

**问题**：
你所谓的"Phase 1 改造"（8人日）包括：
1. 新增常驻监控进程
2. 新增 MQ 解耦
3. 新增 WebSocket 推送
4. 集成 Pytdx/mootdx
5. 实现规则引擎

这叫"改造"吗？这叫"重写整个后端"。8 人日够做什么？

**请回答**：你凭什么认为推翻重建只需 8 人日？

---

## 质疑 2：8 个数据源 + 依赖冲突地狱，生产环境根本跑不稳

**证据**：
- `requirements.txt` 第 13-21 行：8 个数据源依赖
- `requirements.txt` 第 36 行：`litellm>=1.80.10,!=1.82.7,!=1.82.8,<2.0` —— 特定版本排除
- `requirements.txt` 第 37 行：`tiktoken>=0.8.0,<0.12.0` —— 也是版本锁定
- `requirements.txt` 第 22 行：直接依赖 GitHub commit `377049857cc04175dc3cca62121ee41adec6cdb8`

**问题**：
1. `!=1.82.7,!=1.82.8` 说明这两个版本引入过 breaking bug，你确定 future versions 不会再出问题？
2. tiktoken `<0.12.0` 是为了避免 plugin registration issues，这暗示生态兼容性问题
3. 8 个数据源，每个都可能改变 API，你的降级策略完整吗？有测试覆盖吗？
4. 直接依赖 GitHub commit hash，作者如果 force push 覆盖这个 commit 怎么办？

你说"模块化设计易于扩展"，但依赖管理混乱成这样，生产环境谁敢用？

---

## 质疑 3：GitHub Actions 模式不适合 7×24 服务，但这居然是你的主推方案

**证据**：
- 你的文档多处推荐"GitHub Actions 零成本定时运行"
- GitHub Actions 有执行时间限制（单次 6 小时）
- 没有状态持久化，每次冷启动
- GitHub 可以随时改变免费额度政策

**问题**：
目标产品是"7×24 盯 A 股"，这是一个服务（service），不是定时任务（cron job）。你用 GitHub Actions 来跑：
1. 冷启动延迟高
2. 没有连续状态
3. 政策风险
4. 不适合实时监控

你承认这是短板，但你的推荐方案还是"以 daily_stock_analysis 为主干"，为什么？

---

**红队结论**：daily_stock_analysis 适合做"每日简报生成器"，但作为"7×24 盯盘系统"的骨架是完全的 mismatch。
