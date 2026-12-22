<template>
  <article class="resume">
    <!-- 头部 -->
    <header class="resume-head container">
      <div class="resume-id">
        <img v-if="avatar" :src="avatar" :alt="contact.name" class="resume-id__avatar" />
        <span v-else class="resume-id__avatar resume-id__avatar--text">{{ contact.name.slice(0, 1) }}</span>
        <div class="resume-id__info">
          <h1 class="resume-head__title">{{ contact.name }}</h1>
          <p class="resume-head__role">全栈开发 · AI 应用</p>
        </div>
        <button type="button" class="btn btn--line btn--sm resume-print no-print" @click="printResume">
          <Printer :size="14" />
          打印 / 保存 PDF
        </button>
      </div>

      <p class="resume-head__lede">用大模型与工程化思维，构建真正可用的智能产品。</p>

      <div class="resume-contact">
        <a class="resume-contact__item" :href="`mailto:${contact.email}`">
          <Mail :size="14" />
          {{ contact.email }}
        </a>
        <a class="resume-contact__item" :href="contact.github" target="_blank" rel="noopener noreferrer">
          <Github :size="14" />
          github.com/SHIJYang
        </a>
        <router-link to="/" class="resume-contact__item">
          <BookOpen :size="14" />
          个人博客
        </router-link>
      </div>
    </header>

    <!-- 个人简介 -->
    <section class="rs-section container">
      <h2 class="rs-label">个人简介</h2>
      <div class="rs-body">
        <p class="rs-intro">
          计算机科学与技术本科在读，专注全栈开发与 AI 应用落地。现参与时光国际 SaaS 项目开发，曾负责国际园区展示项目的链上交易与 Agent 功能，也有 AI 翻译产品与设备管理中台的实习经历。熟悉从 LLM 接入、流式交互到 RAG / Agent 编排的完整链路，习惯用工程化手段把模型能力落到可用产品里。
        </p>
        <ul class="rs-facts">
          <li><span>求职方向</span>全栈开发 / AI 应用开发</li>
          <li><span>教育背景</span>上海杉达学院 · 计算机科学与技术（本科）</li>
          <li><span>工作经历</span>浙江肯菲 · 浙江霖昀科技</li>
          <li><span>实习经历</span>邻米科技 · 软通动力</li>
        </ul>
      </div>
    </section>

    <!-- 当前专注 -->
    <section class="rs-section container">
      <h2 class="rs-label">当前专注</h2>
      <div class="rs-body">
        <p class="rs-focus__title">全栈开发 · AI 应用</p>
        <p class="rs-focus__desc">
          全栈工程 · 链上交易 · 大模型 API 集成 · Prompt 工程 · RAG 检索增强 · AI Agent 编排，把技术能力落到真实产品里。
        </p>
        <p class="rs-focus__stack">
          <span>链上交易</span>
          <span>Agent</span>
          <span>OpenAI / DeepSeek</span>
          <span>LangChain</span>
          <span>MCP</span>
          <span>Function Calling</span>
          <span>向量数据库</span>
        </p>
      </div>
    </section>

    <!-- 工作经历 -->
    <section class="rs-band">
      <div class="rs-section container">
        <h2 class="rs-label">工作经历</h2>
        <div class="rs-body">
          <div v-for="exp in workExperiences" :key="exp.title" class="rs-exp">
            <div class="rs-exp__meta">
              <time class="rs-exp__date">{{ exp.date }}</time>
              <span class="rs-exp__tag" :class="{ active: exp.active }">{{ exp.tag }}</span>
            </div>
            <div class="rs-exp__main">
              <h3 class="rs-exp__title">{{ exp.title }}</h3>
              <ul v-if="exp.bullets" class="rs-bullets">
                <li v-for="(b, i) in exp.bullets" :key="i" v-html="b"></li>
              </ul>
              <p v-else class="rs-exp__desc" v-html="exp.desc"></p>
            </div>
          </div>
        </div>
      </div>
    </section>

    <!-- 教育背景 -->
    <section class="rs-section container">
      <h2 class="rs-label">教育背景</h2>
      <div class="rs-body">
        <div class="rs-exp">
          <div class="rs-exp__meta">
            <time class="rs-exp__date">{{ education.date }}</time>
            <span class="rs-exp__tag">{{ education.tag }}</span>
          </div>
          <div class="rs-exp__main">
            <h3 class="rs-exp__title">{{ education.title }}</h3>
            <p class="rs-exp__desc" v-html="education.desc"></p>
          </div>
        </div>
      </div>
    </section>

    <!-- 项目经历 -->
    <section class="rs-section container">
      <h2 class="rs-label">项目经历</h2>
      <div class="rs-body rs-projects">
        <article v-for="p in projects" :key="p.title" class="rs-project">
          <p class="rs-project__tag">{{ p.tag }}</p>
          <h3 class="rs-project__title">{{ p.title }}</h3>
          <p class="rs-project__desc">{{ p.desc }}</p>
          <p class="rs-project__stack">{{ p.stack }}</p>
        </article>
      </div>
    </section>

    <!-- 技术栈 -->
    <section class="rs-section container">
      <h2 class="rs-label">技术栈</h2>
      <div class="rs-body">
        <div v-for="group in skillGroups" :key="group.label" class="rs-skill">
          <h3 class="rs-skill__label">{{ group.label }}</h3>
          <p class="rs-skill__items">{{ group.items.join('、') }}</p>
        </div>
      </div>
    </section>

    <!-- 核心优势 -->
    <section class="rs-band rs-band--traits">
      <div class="rs-section container">
        <h2 class="rs-label">核心优势</h2>
        <div class="rs-body">
          <blockquote class="rs-quote">
            “不只会调 API —— 理解模型能力边界，用工程化手段把 AI 变成可靠的产品。”
          </blockquote>
          <ul class="rs-traits">
            <li v-for="t in traits" :key="t">{{ t }}</li>
          </ul>
        </div>
      </div>
    </section>

    <p class="rs-sign container">保持对技术的专注与热爱。</p>
  </article>
</template>

<script setup>
import { computed } from 'vue'
import { BookOpen, Github, Mail, Printer } from 'lucide-vue-next'
import { useConfigStore } from '@/stores/config'

const configStore = useConfigStore()

const contact = {
  name: '施景阳',
  email: '1457794641@qq.com',
  github: 'https://github.com/SHIJYang'
}

const avatar = computed(() => {
  const v = configStore.configData?.blogavatar
  return v && v !== 'null' && v !== 'undefined' ? v : ''
})

function printResume() {
  window.print()
}

const workExperiences = [
  {
    date: '2026.11 — 至今',
    tag: '工作经历',
    active: true,
    title: '浙江肯菲 · 时光国际 SaaS 项目',
    desc: '参与<strong>时光国际 SaaS 项目</strong>开发。'
  },
  {
    date: '2026.09 — 2026.10',
    tag: '全栈开发',
    title: '浙江霖昀科技 · 全栈工程师',
    desc: '参与<strong>国际园区展示项目</strong>，负责<strong>链上交易</strong>与 <strong>Agent</strong> 相关功能开发。'
  },
  {
    date: '2025.09 — 2026.01',
    tag: 'AI 产品实习',
    title: '邻米科技 · AI 应用前端开发实习',
    bullets: [
      '主导「环视译迅」AI 翻译产品前端架构，Vue3 + Vite 搭建性能级组件底座。',
      '对接 LLM 翻译引擎，负责<strong>流式输出</strong>与多模型<strong>路由切换</strong>的交互链路实现。',
      '参与翻译质量 Prompt 调优与多机型兼容优化，首屏渲染时延实测<strong>缩减 20%</strong>。'
    ]
  },
  {
    date: '2024.03 — 2024.08',
    tag: '研发实践',
    title: '软通动力（上海杉达梦工场）· 全栈开发实习',
    bullets: [
      '参与设备管理中台开发，负责权限安全过滤与可视化监控看板。',
      '使用 Pinia 与本地并发分片控制，大幅缩短接口加载响应耗时。'
    ]
  }
]

const education = {
  date: '2022.09 — 至今',
  tag: '学术背景',
  title: '上海杉达学院 · 计算机科学与技术（本科）',
  desc: '系统学习数据结构、操作系统与软件工程；课外科研方向聚焦 <strong>LLM 应用开发</strong>（RAG、Agent、Prompt 工程）。'
}

const projects = [
  {
    tag: 'LLM 集成',
    title: '环视译迅 · AI 翻译助手',
    desc: '集成多模型 LLM 翻译引擎，实现流式译文渲染、语种自动识别与多模型路由降本；Prompt 分层调优提升专有名词翻译准确率。',
    stack: 'Vue3 · Vite · LLM API · SSE'
  },
  {
    tag: 'RAG',
    title: '个人知识库问答系统',
    desc: '文档解析 → 切片 → Embedding 入库 → 向量检索 → LLM 生成，搭建完整 RAG 链路；支持流式问答与引用溯源。',
    stack: 'Python · LangChain · Milvus · DeepSeek'
  },
  {
    tag: 'AI Agent',
    title: '智能行程规划 Agent',
    desc: '基于 Function Calling 实现工具调用：天气、地图、票务 API 自主编排，多轮对话中动态规划行程并给出理由。',
    stack: 'LangGraph · Function Calling · 工具调用'
  },
  {
    tag: '全栈',
    title: '食堂订餐系统',
    desc: '基于 Vue2 + SpringBoot，负责数据库 ER 设计、订单生命周期控制在内的完整业务闭环。',
    stack: 'Vue2 · SpringBoot · MySQL'
  }
]

const skillGroups = [
  {
    label: 'LLM / Agent',
    items: ['LangChain / LangGraph', 'RAG 检索增强', 'Prompt Engineering', 'Embedding', 'MCP 协议', 'HuggingFace', 'Fine-tuning']
  },
  {
    label: '前端工程',
    items: ['Vue 3 / Vue 2', 'React', 'TypeScript', 'Vite', 'UniApp', 'GSAP / TresJS']
  },
  {
    label: '后端 / 数据',
    items: ['Python', 'SpringBoot', 'Node.js', 'MySQL', 'Redis', 'Milvus / FAISS']
  }
]

const traits = [
  '懂 LLM 全链路交互',
  'Prompt 工程调优',
  '前端工程级生态',
  '跨端多端架构',
  '性能深度审计'
]
</script>

<style scoped lang="scss">
.resume {
  padding-bottom: 40px;
}

/* ---- 头部 ---- */
.resume-head {
  padding-top: 64px;
  padding-bottom: 40px;
}

.resume-id {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 16px 18px;
}

.resume-id__avatar {
  width: 64px;
  height: 64px;
  flex-shrink: 0;
  object-fit: cover;
  border-radius: 50%;
  border: 1px solid var(--border);
  background: var(--surface);
}

.resume-id__avatar--text {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  font-family: var(--font-display);
  font-size: 1.6rem;
  color: var(--accent-strong);
  background: var(--accent-soft);
}

.resume-id__info {
  min-width: 0;
}

.resume-head__title {
  margin: 0;
  font-family: var(--font-display);
  font-size: clamp(2.4rem, 5vw, 3.6rem);
  font-weight: 500;
  line-height: 1.05;
  letter-spacing: -0.035em;
  color: var(--text-primary);
  animation: rise-in 0.8s var(--ease-out) both;
}

.resume-head__role {
  margin: 8px 0 0;
  font-family: var(--font-ui);
  font-size: 14px;
  font-weight: 500;
  letter-spacing: 0.06em;
  color: var(--accent-strong);
}

.resume-print {
  margin-left: auto;
  flex-shrink: 0;
}

.resume-head__lede {
  max-width: 26em;
  margin: 24px 0 0;
  font-family: var(--font-body);
  font-size: 1.12rem;
  line-height: 1.85;
  color: var(--text-secondary);
  animation: rise-in 0.8s 0.08s var(--ease-out) both;
}

.resume-contact {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px 22px;
  margin-top: 20px;
}

.resume-contact__item {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  font-family: var(--font-ui);
  font-size: 13px;
  color: var(--text-secondary);
  transition: color 0.2s;
}

.resume-contact__item:hover {
  color: var(--accent-strong);
}

/* ---- 个人简介 ---- */
.rs-intro {
  max-width: 40em;
  margin: 0 0 22px;
  font-family: var(--font-body);
  font-size: 1.02rem;
  line-height: 1.9;
  color: var(--text-secondary);
}

.rs-facts {
  list-style: none;
  margin: 0;
  padding: 0;
  display: flex;
  flex-direction: column;
}

.rs-facts li {
  display: grid;
  grid-template-columns: 84px minmax(0, 1fr);
  gap: 16px;
  padding: 10px 0;
  border-top: 1px solid var(--border);
  font-family: var(--font-body);
  font-size: 0.94rem;
  line-height: 1.7;
  color: var(--text-primary);
}

.rs-facts li:last-child {
  border-bottom: 1px solid var(--border);
}

.rs-facts span {
  font-family: var(--font-ui);
  font-size: 12px;
  letter-spacing: 0.06em;
  line-height: 1.9;
  color: var(--text-muted);
}

/* ---- 通用版块 ---- */
.rs-section {
  display: grid;
  grid-template-columns: 180px minmax(0, 1fr);
  gap: 40px;
  padding-top: 52px;
  padding-bottom: 52px;
}

.rs-label {
  margin: 0;
  padding-top: 4px;
  font-family: var(--font-ui);
  font-size: 13px;
  font-weight: 600;
  letter-spacing: 0.1em;
  color: var(--text-muted);
}

.rs-body {
  min-width: 0;
}

.rs-band {
  background: var(--surface);
  border-top: 1px solid var(--border);
  border-bottom: 1px solid var(--border);
}

.rs-band .rs-section {
  padding-top: 48px;
  padding-bottom: 48px;
}

/* ---- 当前专注 ---- */
.rs-focus__title {
  margin: 0 0 14px;
  font-family: var(--font-display);
  font-size: clamp(1.8rem, 3.2vw, 2.4rem);
  font-weight: 500;
  letter-spacing: -0.025em;
  line-height: 1.2;
}

.rs-focus__desc {
  max-width: 32em;
  margin: 0 0 20px;
  font-family: var(--font-body);
  font-size: 1rem;
  line-height: 1.85;
  color: var(--text-secondary);
}

.rs-focus__stack {
  display: flex;
  flex-wrap: wrap;
  gap: 6px 0;
  margin: 0;
  font-family: var(--font-ui);
  font-size: 13px;
  color: var(--accent-strong);
}

.rs-focus__stack span:not(:last-child)::after {
  content: '/';
  margin: 0 10px;
  color: var(--border);
}

/* ---- 成长轨迹 ---- */
.rs-exp {
  display: grid;
  grid-template-columns: 150px minmax(0, 1fr);
  gap: 24px;
  padding: 26px 0;
  border-top: 1px solid var(--border);
}

.rs-exp:first-child {
  padding-top: 0;
  border-top: none;
}

.rs-exp__meta {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 8px;
}

.rs-exp__date {
  font-family: var(--font-mono);
  font-size: 12px;
  color: var(--text-muted);
  white-space: nowrap;
}

.rs-exp__tag {
  font-family: var(--font-ui);
  font-size: 12px;
  padding: 2px 8px;
  color: var(--text-secondary);
  border: 1px solid var(--border);
  border-radius: 2px;
}

.rs-exp__tag.active {
  color: var(--accent-strong);
  background: var(--accent-soft);
  border-color: var(--accent-medium);
}

.rs-exp__title {
  margin: 0 0 10px;
  font-family: var(--font-display);
  font-size: 1.32rem;
  font-weight: 500;
  letter-spacing: -0.015em;
  line-height: 1.4;
  color: var(--text-primary);
}

.rs-bullets {
  margin: 0;
  padding: 0;
  list-style: none;
  display: flex;
  flex-direction: column;
  gap: 6px;
}

.rs-bullets li {
  position: relative;
  padding-left: 16px;
  font-family: var(--font-body);
  font-size: 0.94rem;
  line-height: 1.8;
  color: var(--text-secondary);
}

.rs-bullets li::before {
  content: '';
  position: absolute;
  left: 0;
  top: 0.78em;
  width: 7px;
  height: 1px;
  background: var(--accent);
}

.rs-bullets :deep(strong),
.rs-exp__desc :deep(strong) {
  color: var(--accent-strong);
  font-weight: 600;
}

.rs-exp__desc {
  margin: 0;
  font-family: var(--font-body);
  font-size: 0.94rem;
  line-height: 1.8;
  color: var(--text-secondary);
}

/* ---- 项目 ---- */
.rs-projects {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 32px 40px;
}

.rs-project {
  padding-top: 18px;
  border-top: 1px solid var(--border);
  display: flex;
  flex-direction: column;
}

.rs-project__tag {
  margin: 0 0 10px;
  font-family: var(--font-ui);
  font-size: 12px;
  font-weight: 600;
  letter-spacing: 0.06em;
  color: var(--accent-strong);
}

.rs-project__title {
  margin: 0 0 10px;
  font-family: var(--font-display);
  font-size: 1.32rem;
  font-weight: 500;
  letter-spacing: -0.015em;
  line-height: 1.35;
}

.rs-project__desc {
  flex: 1;
  margin: 0 0 16px;
  font-family: var(--font-body);
  font-size: 0.93rem;
  line-height: 1.8;
  color: var(--text-secondary);
}

.rs-project__stack {
  margin: 0;
  padding-top: 10px;
  border-top: 1px dashed var(--border);
  font-family: var(--font-mono);
  font-size: 11px;
  letter-spacing: 0.02em;
  color: var(--text-muted);
}

/* ---- 技术栈 ---- */
.rs-skill {
  display: grid;
  grid-template-columns: 150px minmax(0, 1fr);
  gap: 24px;
  padding: 16px 0;
  border-top: 1px solid var(--border);
}

.rs-skill:first-child {
  padding-top: 0;
  border-top: none;
}

.rs-skill__label {
  margin: 0;
  font-family: var(--font-ui);
  font-size: 13px;
  font-weight: 600;
  letter-spacing: 0.04em;
  color: var(--text-primary);
}

.rs-skill__items {
  margin: 0;
  font-family: var(--font-body);
  font-size: 0.95rem;
  line-height: 1.8;
  color: var(--text-secondary);
}

/* ---- 自驱特质 ---- */
.rs-quote {
  margin: 0 0 24px;
  max-width: 26em;
  font-family: var(--font-display);
  font-size: clamp(1.3rem, 2.4vw, 1.7rem);
  font-weight: 500;
  line-height: 1.6;
  letter-spacing: -0.01em;
  color: var(--text-primary);
}

.rs-traits {
  display: flex;
  flex-wrap: wrap;
  gap: 8px 26px;
  margin: 0;
  padding: 0;
  list-style: none;
}

.rs-traits li {
  position: relative;
  padding-left: 14px;
  font-family: var(--font-body);
  font-size: 0.94rem;
  color: var(--text-secondary);
}

.rs-traits li::before {
  content: '';
  position: absolute;
  left: 0;
  top: 0.72em;
  width: 6px;
  height: 1px;
  background: var(--accent);
}

.rs-sign {
  margin-top: 0;
  padding-top: 36px;
  padding-bottom: 12px;
  font-family: var(--font-body);
  font-size: 0.9rem;
  color: var(--text-muted);
  text-align: center;
}

@media (max-width: 900px) {
  .rs-section {
    grid-template-columns: 1fr;
    gap: 18px;
    padding-top: 40px;
    padding-bottom: 40px;
  }

  .rs-label {
    padding-top: 0;
  }
}

@media (max-width: 640px) {
  .resume-head {
    padding-top: 36px;
    padding-bottom: 28px;
  }

  .resume-print {
    margin-left: 0;
    width: 100%;
  }

  .resume-head__lede {
    margin-top: 18px;
    font-size: 1rem;
  }

  .rs-facts li {
    grid-template-columns: 1fr;
    gap: 2px;
  }

  .rs-exp {
    grid-template-columns: 1fr;
    gap: 10px;
    padding: 20px 0;
  }

  .rs-exp__meta {
    flex-direction: row;
    align-items: center;
    gap: 12px;
  }

  .rs-projects {
    grid-template-columns: 1fr;
    gap: 26px;
  }

  .rs-skill {
    grid-template-columns: 1fr;
    gap: 4px;
  }
}

/* ---- 打印 / 导出 PDF ---- */
@media print {
  :global(.site-header),
  :global(.site-footer),
  :global(.skip-link),
  .no-print {
    display: none !important;
  }

  :global(body),
  :global(.site) {
    background: #fff !important;
    background-image: none !important;
  }

  :global(.container) {
    max-width: none;
    padding: 0 !important;
  }

  .resume {
    padding: 0;
  }

  .resume-head {
    padding-top: 0;
    padding-bottom: 18px;
  }

  .resume-head__title,
  .resume-head__lede {
    animation: none;
  }

  .rs-section {
    padding-top: 20px;
    padding-bottom: 20px;
  }

  .rs-band {
    background: #fff;
    border-color: #ddd;
  }

  .rs-exp,
  .rs-project,
  .rs-skill,
  .rs-facts li,
  .rs-intro {
    break-inside: avoid;
  }
}
</style>
