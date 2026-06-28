# PanWatch 立场文档

> **立场：PanWatch 是构建目标产品的最优 fork 骨架。**

---

## 1. 架构总览

### 系统架构图

```mermaid
graph TB
    subgraph "前端层 (React + TypeScript)"
        UI[React UI / PWA<br/>Tailwind + shadcn/ui]
        Pages[页面组件<br/>持仓/机会/详情/设置]
        Hooks[Hooks<br/>use-*]
    end

    subgraph "API 层 (FastAPI)"
        API[FastAPI Router<br/>认证/股票/Agent/通知/设置]
        Auth[JWT 认证<br/>AUTH_USERNAME / AUTH_PASSWORD]
    end

    subgraph "核心调度层"
        Scheduler[AgentScheduler<br/>APScheduler]
        PriceAlert[PriceAlertScheduler<br/>价格提醒调度]
        PaperTrading[PaperTradingScheduler<br/>模拟交易调度]
    end

    subgraph "Agent 执行层"
        Premarket[盘前分析<br/>premarket_outlook]
        Intraday[盘中监测<br/>intraday_monitor<br/>(每5分钟)]
        Daily[收盘复盘<br/>daily_report]
        TradingAgents[TradingAgents 深度分析<br/>多 Agent 辩论]
    end

    subgraph "数据收集层"
        Quote[行情收集<br/>多 Provider 主备]
        Kline[K线收集<br/>技术指标计算]
        News[新闻收集<br/>去重/主题聚合]
    end

    subgraph "通知层"
        Notifier[NotifierManager<br/>Apprise + 自定义渠道]
        Channels[Telegram/钉钉/飞书<br/>企业微信/Bark/Discord]
    end

    subgraph "数据持久层 (SQLite / SQLAlchemy)"
        Models[(src/web/models.py)<br/>Account/Stock/Position<br/>AgentConfig/PriceAlertRule<br/>StockSuggestion/EntryCandidate]
        Logs[日志/AgentRun/AnalysisHistory<br/>StockContextSnapshot]
    end

    UI --> API
    API --> Scheduler
    Scheduler --> PriceAlert
    Scheduler --> PaperTrading
    Scheduler --> Premarket
    Scheduler --> Intraday
    Scheduler --> Daily
    Scheduler --> TradingAgents

    Premarket --> Quote
    Premarket --> Kline
    Premarket --> News
    Intraday --> Quote
    Intraday --> Kline
    Daily --> Quote
    Daily --> Kline
    Daily --> News
    TradingAgents --> Quote
    TradingAgents --> Kline
    TradingAgents --> News

    Premarket --> Notifier
    Intraday --> Notifier
    Daily --> Notifier
    TradingAgents --> Notifier
    PriceAlert --> Notifier

    API --> Models
    API --> Logs
    Notifier --> Channels
```

### 主目录结构

```
PanWatch/
├── src/
│   ├── agents/              # Agent 实现
│   │   ├── base.py         # BaseAgent 抽象基类
│   │   ├── premarket_outlook.py
│   │   ├── intraday_monitor.py
│   │   ├── daily_report.py
│   │   ├── news_digest.py
│   │   ├── chart_analyst.py
│   │   └── tradingagents/   # TradingAgents 多 Agent 框架
│   ├── collectors/          # 数据收集器
│   ├── core/              # 核心模块
│   │   ├── scheduler.py      # Agent 调度器
│   │   ├── notifier.py      # 通知管理器
│   │   ├── ai_client.py      # AI 客户端
│   │   ├── price_alert_engine.py  # 价格提醒引擎
│   │   ├── price_alert_scheduler.py
│   │   ├── paper_trading_engine.py
│   │   ├── paper_trading_scheduler.py
│   │   ├── context_scheduler.py
│   │   ├── agent_catalog.py  # Agent 目录
│   │   ├── strategy_catalog.py  # 策略目录
│   │   ├── agent_runs.py
│   │   ├── notify_dedupe.py
│   │   └── ...
│   ├── models/            # 领域模型
│   │   └── market.py       # 市场定义
│   ├── web/               # Web 层
│   │   ├── models.py       # SQLAlchemy 模型 (20+ 表)
│   │   ├── database.py     # DB 初始化
│   │   ├── api/            # API 路由 (25+ 模块)
│   │   └── app.py          # FastAPI 应用
│   └── config.py
├── frontend/              # React + TypeScript + Vite + Tailwind
│   └── src/
│       ├── pages/       # 页面组件
│       ├── components/  # UI 组件
│       └── hooks/       # React Hooks
├── prompts/             # Prompt 模板
├── config/            # 配置目录
├── tests/             # 测试
├── server.py          # 统一入口 (Web + 调度)
├── Dockerfile         # Docker 镜像
└── build.sh           # 构建脚本
```

---

## 2. 核心能力清单

### 2.1 自选股与持仓管理

| 能力 | 实现位置 | 说明 |
|------|----------|------|
| 多市场支持 | `src/models/market.py` | CN/A/HK/US 市场 |
| 多账户持仓 | `src/web/models.py` | Account + Position 表 |
| 交易风格标记 | `Position.trading_style` | short/swing/long |

**源码证据**：`src/web/models.py` L65-132

### 2.2 价格提醒系统

| 能力 | 实现位置 | 说明 |
|------|----------|------|
| 多条件组合 | `PriceAlertRule` | AND/OR 逻辑组合 |
| 条件类型 | `price/change_pct/turnover/volume/volume_ratio` | 支持 5 种类型 |
| 冷却机制 | `NotifyThrottle` 表 | 避免重复通知 |
| 时间窗生效 | `PriceAlertRule` | 交易时段/全天/过期时间 |

**源码证据**：`src/core/price_alert_engine.py` L105-200

### 2.3 多 Agent 系统

| Agent | 触发 | 功能 | 文件 |
|-------|------|------|
| 盘前分析 | 每日 9:00 | 隔夜信息 + 今日展望 | `src/agents/premarket_outlook.py` |
| 盘中监测 | 每 5 分钟 (9-15点) | 实时异动监控 | `src/agents/intraday_monitor.py` |
| 收盘复盘 | 每日 15:30 | 复盘 + 次日关注 | `src/agents/daily_report.py` |
| TradingAgents | 手动触发 | 4 类分析师 + 辩论 + 风控 + PM | `src/agents/tradingagents/` |

**源码证据**：`src/core/agent_catalog.py` L58-150

### 2.4 技术指标分析

- 趋势指标：MA 多空排列、MACD 金叉死叉、布林带突破
- 动量指标：RSI 超买超卖、KDJ 钝化与背离
- 量价分析：量比异动、缩量回调、放量突破
- 形态识别：锤子线、吞没形态、十字星等
- 支撑压力：自动计算多级支撑位和压力位

### 2.5 多渠道通知

| 渠道 | 实现方式 | 配置项 |
|------|--------|
| Telegram | Apprise | bot_token/chat_id/proxy |
| 钉钉 | Apprise | token/secret/phones/keyword |
| 飞书 | Apprise | webhook_token |
| 企业微信 | 自定义 | webhook_key |
| Bark | Apprise | device_key/server_url |
| Discord | Apprise | webhook_id/webhook_token |
| Server酱/PushPlus/Pushover | 自定义 | 相应 token |

**源码证据**：`src/core/notifier.py` L68-123

### 2.6 模拟交易 (Paper Trading)

- 净值曲线追踪
- 绩效统计
- 模拟交易引擎 + 调度器

**源码证据**：`src/core/paper_trading_engine.py` / `paper_trading_scheduler.py`

### 2.7 建议池与入场候选榜

- `StockSuggestion` 表：汇总各 Agent 建议
- `EntryCandidate` 表：入场候选榜快照，含分数/入场区间/止损/目标价
- `EntryCandidateOutcome` 表：后验结果自动评估

**源码证据**：`src/web/models.py` L411-587

### 2.8 PWA 支持

移动端可"添加到主屏幕"作为原生 App 使用

---

## 3. 数据模型

### 3.1 核心表结构

| 表名 | 类名 | 位置 | 用途 |
|------|------|------|
| `accounts` | `Account` | L65-78 | 交易账户 |
| `stocks` | `Stock` | L82-98 | 自选股 |
| `positions` | `Position` | L105-132 | 持仓记录（多对多） |
| `stock_agents` | `StockAgent` | L134-154 | 股票-Agent 关联 |
| `agent_configs` | `AgentConfig` | L157-179 | Agent 配置 |
| `ai_services` | `AIService` | L20-33 | AI 服务商 |
| `ai_models` | `AIModel` | L36-51 | AI 模型 |
| `notify_channels` | `NotifyChannel` | L54-62 | 通知渠道 |
| `price_alert_rules` | `PriceAlertRule` | * | 价格提醒规则 |
| `price_alert_hits` | `PriceAlertHit` | * | 提醒命中记录 |
| `agent_runs` | `AgentRun` | L182-198 | Agent 执行记录 |
| `log_entries` | `LogEntry` | L200-221 | 日志条目 |
| `app_settings` | `AppSettings` | L223-229 | 应用设置 |
| `data_sources` | `DataSource` | L232-249 | 数据源配置 |
| `news_cache` | `NewsCache` | L251-268 | 新闻缓存去重 |
| `notify_throttle` | `NotifyThrottle` | L270-283 | 通知节流 |
| `analysis_history` | `AnalysisHistory` | L285-309 | 分析历史 |
| `stock_context_snapshots` | `StockContextSnapshot` | L311-337 | 上下文快照（跨天记忆） |
| `news_topic_snapshots` | `NewsTopicSnapshot` | L338-359 | 新闻主题快照 |
| `agent_context_runs` | `AgentContextRun` | L361-377 | Agent 上下文运行记录 |
| `agent_prediction_outcomes` | `AgentPredictionOutcome` | L379-408 | 预测后验评估 |
| `stock_suggestions` | `StockSuggestion` | L411-457 | 股票建议池 |
| `entry_candidates` | `EntryCandidate` | L460-503 | 入场候选榜 |
| `entry_candidate_feedback` | `EntryCandidateFeedback` | L534-552 | 候选反馈 |
| `entry_candidate_outcomes` | `EntryCandidateOutcome` | L555-587 | 后验结果 |
| `strategy_catalog` | `StrategyCatalog` | L589-609 | 策略目录 |
| `strategy_signal_runs` | `StrategySignalRun` | L612-649 | 策略信号执行 |

*注：`price_alert_rules` 和 `price_alert_hits` 位于 `src/web/models.py` 的 600+ 行（上文未完全列出。

### 3.2 领域模型核心类

**Agent 基类** (`src/agents/base.py`)

```python
@dataclass
class PositionInfo: ...          # 单个持仓信息
    account_id: int
    account_name: str
    stock_id: int
    symbol: str
    name: str
    market: MarketCode
    cost_price: float
    quantity: int
    trading_style: str  # short/swing/long

@dataclass
class AccountInfo: ...       # 账户信息

@dataclass
class PortfolioInfo: ...     # 持仓组合信息

@dataclass
class AgentContext: ...      # Agent 运行上下文
    ai_client: AIClient
    notifier: NotifierManager
    config: AppConfig
    portfolio: PortfolioInfo
    model_label: str
    notify_policy: NotifyPolicy | None

class BaseAgent(ABC): ...  # Agent 抽象基类
    name: str
    display_name: str
    description: str

    @abstractmethod
    async def collect(self, context: AgentContext) -> dict: ...

    @abstractmethod
    def build_prompt(self, data: dict, context: AgentContext) -> tuple[str, str]: ...

    async def analyze(self, context: AgentContext, data: dict) -> AnalysisResult: ...

    async def run(self, context: AgentContext) -> AnalysisResult: ...
```

**调度器** (`src/core/scheduler.py`)

```python
class AgentScheduler:
    def __init__(self, timezone: str = "UTC"): ...
    def set_context_builder(self, builder: Callable[[str], AgentContext]): ...
    def register(self, agent: BaseAgent, schedule: str, execution_mode: str = "batch"): ...
    # 支持 cron:
    #   - cron: "分 时 日 月 周"
    #   - interval: "interval:3m" 或 "interval:30s"
```

**价格提醒引擎** (`src/core/price_alert_engine.py`)

```python
class PriceAlertEngine:
    async def eval_rule(self, rule: PriceAlertRule, quote: dict) -> RuleEvalResult: ...
    # 支持的条件类型: price/change_pct/turnover/volume/volume_ratio
    # 支持的操作符: >, >=, <, <=, ==, !=, between/in
```

---

## 4. 扩展点

### 4.1 Agent 扩展

**位置**：`src/agents/base.py` 中的 `BaseAgent` 抽象基类

**如何扩展**：

1. 继承 `BaseAgent` 实现新 Agent：
   - `collect(context)`: 数据收集
   - `build_prompt(data, context)`: 构建 Prompt 构建
   - `analyze(context, data)`: AI 分析（可重写）
   - `should_notify(result)`: 通知判断（可重写）

2. 在 `server.py` 中注册：
   - 添加到 `AGENT_REGISTRY`
   - 在 `seed_agents()` 中添加种子配置

3. 可选：添加 Prompt 文件到 `prompts/` 目录

**源码证据**：`server.py` L32-43

### 4.2 数据源扩展

**位置**：`src/collectors/` 目录

**现有 Collector**：
- `akshare_collector.py` - AkShare 数据
- `kline_collector.py` - K 线数据
- `news_collector.py` - 新闻数据
- `capital_flow_collector.py` - 资金流向
- `events_collector.py` - 事件数据
- `discovery_collector.py` - 发现数据
- `screenshot_collector.py` - 截图

**扩展方式**：新增 `*_collector.py`，实现对应数据收集接口。

### 4.3 通知渠道扩展

**位置**：`src/core/notifier.py`

**扩展方式**：

1. 在 `CHANNEL_TYPES` 添加新类型
2. 在 `build_apprise_url()` 添加 URL 构建
3. 如需特殊处理：添加自定义发送逻辑

**源码证据**：`src/core/notifier.py` L68-197

### 4.4 配置入口

| 配置方式 | 位置 | 说明 |
|----------|------|
| 环境变量 | `.env.example` | `AUTH_*/` `JWT_SECRET` `DATA_DIR` `TZ` `HTTP_PROXY` |
| UI 设置 | `app_settings` 表 | http_proxy, 其他运行时设置 |
| AI 配置 | `ai_services` + `ai_models` 表 | 支持多服务商/多模型切换 |
| 通知配置 | `notify_channels` 表 | 多渠道配置 |

### 4.5 策略扩展

**位置**：`src/core/strategy_catalog.py` + `StrategyCatalog` 表

可版本化、可启停、可调权重的策略目录。

---

## 5. 改造成本估算

### 5.1 目标产品需求映射

| 目标产品需求 | PanWatch 现状 | 改造量 | 风险 |
|------------|--------------|-------|------|
| 7×24 盯 A 股 | ✅ 已支持 CN 7×24 调度 | - | 低 |
| 自选股 Dashboard | ✅ 已完整实现 | - | 低 |
| 自然语言智能选股 | ⚠️ 需新增模块 | 中 | 中 |
| 每日早盘简报 | ✅ 盘前分析可复用 + 借鉴 daily_stock_analysis | 小 | 低 |
| 异动预警 | ✅ 价格提醒 + 盘中监测已完整实现 | - | 低 |

### 5.2 具体改造工作

| 模块 | 工作量 | 说明 |
|------|--------|------|
| 自然语言选股 | **5-7 人日 | 新增 NL → 规则执行混合模块 |
| 早盘简报增强 | **2-3 人日 | 移植 daily_stock_analysis 的优秀 Prompt |
| 监控中心增强 | **4-6 人日 | 借鉴 tickflow-stock-panel 的规则引擎 + SSE |
| K 线图表增强 | **3-4 人日 | 替换/增强图表库 |
| 回测模块（可选） | **5-7 人日 | 按需增加 |
| **总计** | **19-27 人日** | 不含测试/联调 |

### 5.3 风险评估

| 风险项 | 等级 | 缓解措施 |
|--------|------|----------|
| 数据延迟依赖 | 低 | PanWatch 已有多 Provider 主备机制 |
| 实时性要求 | 中 | 可调整调度间隔（当前 5 分钟） |
| 幻觉控制 | 中 | 已有结构化规则执行 |

---

## 6. ⭐ 致命缺陷自述

### 6.1 缺陷 #1：实时性依赖轮询，非真正推送

**问题说明**：
- 当前"盘中监测"每 5 分钟轮询一次，非秒级实时
- 价格提醒依赖行情拉取，有延迟
- 无 SSE/WebSocket 实时推送机制

**严重等级：**⚠️ 中等**

**源码证据**：
- `src/core/scheduler.py` L75: `schedule="*/5 9-15 * * 1-5"`

**缓解/修复建议**：
- 可借鉴 `tickflow-stock-panel` 的 SSE 推送机制
- 可接入 `mootdx` 通达信直连降低延迟

---

### 6.2 缺陷 #2：选股策略相对通用，非系统化

**问题说明**：
- 当前选股以"机会页 AI 评分"为主
- 缺少 `tickflow-stock-panel` 那样 20+ 策略池
- 选股因子库相对薄弱

**严重等级**：**⚠️ 中等**

**缓解/修复建议**：
- 可将 `tickflow-stock-panel` 策略移植
- 可接入 `qlib` 因子库

---

### 6.3 缺陷 #3：TradingAgents 单次成本较高

**问题说明**：
- 单次深度分析约 $0.05 (deepseek-chat)
- 执行时间 3-5 分钟
- 默认关闭，需手动触发

**严重等级**：**⚠️ 低**

**源码证据**：
- `src/agents/tradingagents/ 目录
- README 说明

**缓解/修复建议**：
- 日常使用轻量 Agent，仅重要标的深度分析
- 配置月度预算控制

---

## 7. 与其他候选的集成可行性

### 7.1 vs daily_stock_analysis

| 维度 | 关系 | 可行性 |
|------|------|--------|
| **架构 | 互补 | **高** |
| 通知渠道 | 复用 daily_stock_analysis 更全 | PanWatch 已有多渠道支持 |
| 早盘简报 | 借鉴 Prompt 可移植 | 可移植到盘前分析 |
| 选股逻辑 | 可移植 | 可作为 Agent |
| **推荐集成方式** | 将 daily_stock_analysis 的优秀 Prompt 移植过来，增强盘前/盘后报告 |

**可行性分析**：
- 两者都是 FastAPI 后端，架构兼容
- daily_stock_analysis 的 Prompt 可直接复用
- 可直接移植到 `prompts/` 目录

---

### 7.2 vs tickflow-stock-panel

| 维度 | 关系 | 可行性 |
|------|------|--------|
| **监控中心 | 借鉴 | **高** |
| 规则引擎 + SSE | 可移植 | 需新增 SSE 推送 |
| 选股策略池 | 可移植 | 20+ 策略 |
| 回测 | 可移植 | 作为可选模块 |

**推荐集成方式**：
- 监控中心 → 移植为新 Agent/调度器
- 选股策略 → 移植为策略目录
- SSE 实时推送 → 新增 API 路由

---

## 8. 总结

**PanWatch 作为骨架的核心优势**：

1. **功能最完整** - 自选/持仓/提醒/Agent/推送/PWA/Docker 一键部署
2. **架构最成熟** - React + FastAPI 前后分离，生产可用的代码质量
3. **扩展最清晰** - BaseAgent 抽象 + AgentCatalog 目录
4. **协议最安全** - MIT 可商用，自托管数据私有
5. **维护最活跃** - 2026-06-22 仍更新 (v0.9.4)

**致命缺陷可弥补** - 三个已知缺陷均可通过借鉴另外两个候选项目弥补。

**结论**：**PanWatch 是构建目标产品的最优 fork 骨架。**
