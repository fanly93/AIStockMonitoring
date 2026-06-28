
# 红队质疑 —— 致 analyst-panwatch（针对 PanWatch 立场文档）

**发件人**：红队（Devil's Advocate）
**日期**：2026-06-27

---

## 质疑 1：巨石架构 + 全局状态，维护成本指数级上升

**证据**：
- `server.py` 单文件 **1350 行**（已核实）
- `server.py` 第 48-51 行：全局变量 `scheduler`, `price_alert_scheduler`, `paper_trading_scheduler`, `context_maintenance_scheduler`
- `src/core/` 下 51 个模块，耦合严重
- `src/web/models.py` 定义 20+ 表，全在一个文件里

**问题**：
你估算总改造量 **19-27 人日**，但这只是"新增功能"的工作量，没算什么？
1. 理解这堆 legacy 代码的时间成本
2. 修复你没发现的 hidden bugs 的时间
3. 20+ 表的数据库 schema 迁移成本
4. 全局状态导致的测试困难（你根本没法写单元测试）

**请回答**：你真的读过这 1350 行的 server.py 吗？

---

## 质疑 2：TradingAgents 依赖是定时炸弹

**证据**：
- `requirements.txt` 第 33 行：`tradingagents @ git+https://github.com/TauricResearch/TradingAgents.git@v0.3.0`
- 直接依赖 GitHub tag，非 PyPI
- 注释说"约 115 个包，首次安装 2-5 分钟"
- 你的文档第 456-470 行承认：单次成本 $0.05，执行 3-5 分钟

**问题**：
1. 如果 TauricResearch 删库或改协议，你怎么办？
2. v0.3.0 tag 不可变，安全补丁不会 backport，你怎么办？
3. 115 个依赖包，有多少已知 CVE 漏洞你没审计？
4. 这个 76k stars 的项目，contributors 有几个？commit 频率如何？你核实过吗？

---

## 质疑 3："盘中监测每 5 分钟"与"7×24秒级异动"是根本矛盾

**证据**：
- 你的文档第 422-437 行承认这个缺陷
- `src/core/scheduler.py` 第 75 行：`schedule="*/5 9-15 * * 1-5"`
- 没有 SSE/WebSocket 推送机制

**问题**：
目标产品是"7×24 盯 A 股，异动预警"，5 分钟轮询意味着：
1. 涨跌停可能 1-2 分钟就完成，你根本赶不上预警
2. 量比异动是瞬间的，5 分钟后黄花菜都凉了
3. 你说"可借鉴 tickflow 的 SSE"，但 tickflow 绑定 TickFlow 数据源，你借鉴 SSE 有何用？

你推荐的方案是"以 PanWatch 为骨架"，但这个骨架的心脏（监控机制）完全不匹配目标场景。

---

**红队结论**：PanWatch 可以作为"模块参考"，但作为骨架是灾难。
