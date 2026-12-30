<template>
  <div class="ai-center">
    <header class="center-head">
      <UiButton :icon="Refresh" :loading="loading" @click="load">刷新</UiButton>
    </header>

    <section class="metric-grid" aria-label="AI 能力概览">
      <article class="metric-card metric-card--wide">
        <span class="metric-label">当前模型</span>
        <strong class="metric-value metric-value--model">
          {{ activeProvider ? activeProvider.name : '未配置' }}
        </strong>
        <span v-if="activeProvider" class="metric-hint">{{ activeProvider.model }}</span>
      </article>
      <article class="metric-card">
        <span class="metric-label">启用 Skill</span>
        <strong class="metric-value">{{ enabledSkillCount }}<small>/ {{ skills.length }}</small></strong>
      </article>
      <article class="metric-card">
        <span class="metric-label">启用工具</span>
        <strong class="metric-value">{{ enabledToolCount }}<small>/ {{ tools.length }}</small></strong>
      </article>
      <article class="metric-card">
        <span class="metric-label">人设性格</span>
        <strong class="metric-value">{{ enabledPersonaCount }}<small>/ {{ personaTotal }}</small></strong>
      </article>
    </section>

    <section v-loading="loading" class="center-body">
      <UiTabs v-model="activeTab" class="center-tabs" @tab-change="onTabChange">
        <UiTabPane label="能力与性格" name="capabilities">
          <CapabilityPanel :config="agentConfig" @changed="onAgentChanged" />
        </UiTabPane>
        <UiTabPane label="模型供应商" name="providers">
          <ProviderPanel :providers="providers" @changed="onProvidersChanged" />
        </UiTabPane>
      </UiTabs>
    </section>
  </div>
</template>

<script setup>
import { computed, onMounted, ref, watch } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { UiMessage } from '@/components/ui/feedback'
import { Refresh } from '@/components/ui/icons'
import { getAiAgentConfig } from '@/api/aiAgent'
import { getAiProviders } from '@/api/aiProvider'
import CapabilityPanel from './components/CapabilityPanel.vue'
import ProviderPanel from './components/ProviderPanel.vue'

const route = useRoute()
const router = useRouter()

const loading = ref(false)
const agentConfig = ref(null)
const providers = ref([])

const skills = computed(() => agentConfig.value?.skills || [])
const tools = computed(() => agentConfig.value?.tools || [])
const enabledSkillCount = computed(() => skills.value.filter((item) => item.enabled).length)
const enabledToolCount = computed(() => tools.value.filter((item) => item.enabled).length)
const personaList = computed(() => agentConfig.value?.personas?.personas || [])
const enabledPersonaCount = computed(() => personaList.value.filter((item) => item.enabled).length)
const personaTotal = computed(() => personaList.value.length)
const activeProvider = computed(() => providers.value.find((item) => item.isActive === 1) || null)

function resolveTab(raw) {
  return raw === 'providers' ? 'providers' : 'capabilities'
}

const activeTab = ref(resolveTab(route.query.tab))

watch(
  () => route.query.tab,
  (value) => {
    activeTab.value = resolveTab(value)
  }
)

function onTabChange(name) {
  if (resolveTab(route.query.tab) === name) return
  void router.replace({ query: { ...route.query, tab: name } })
}

function applyAgentConfig(config) {
  agentConfig.value = config
}

function onAgentChanged(config) {
  agentConfig.value = config
}

function onProvidersChanged(list) {
  providers.value = Array.isArray(list) ? list : []
}

async function load() {
  loading.value = true
  try {
    const [config, providerRes] = await Promise.all([getAiAgentConfig(), getAiProviders()])
    agentConfig.value = config
    providers.value = Array.isArray(providerRes) ? providerRes : providerRes?.data || []
  } catch (e) {
    UiMessage.error(e?.message || 'AI 配置加载失败')
  } finally {
    loading.value = false
  }
}

onMounted(load)
</script>

<style scoped lang="scss">
.ai-center {
  display: flex;
  flex-direction: column;
  gap: 14px;
}

.center-head {
  display: flex;
  align-items: center;
  justify-content: flex-end;
  gap: 14px;
}

.metric-grid {
  display: grid;
  grid-template-columns: minmax(220px, 1.45fr) repeat(3, minmax(130px, 1fr));
  gap: 10px;
}

.metric-card {
  display: flex;
  flex-direction: column;
  gap: 4px;
  min-width: 0;
  padding: 12px 14px;
  background: var(--bg-elevated);
  border: 1px solid var(--border-subtle);
  border-radius: 10px;
}

.metric-card--wide {
  border-left: 3px solid var(--accent);
}

.metric-label {
  color: var(--text-muted);
  font-size: 11.5px;
  letter-spacing: 0.02em;
}

.metric-value {
  color: var(--text-primary);
  font-family: var(--font-display);
  font-size: 1.55rem;
  font-weight: 600;
  line-height: 1.2;
  overflow-wrap: anywhere;

  small {
    color: var(--text-muted);
    font-family: var(--font-ui);
    font-size: 12px;
    font-weight: 400;
  }
}

.metric-value--model {
  font-size: 1.15rem;
  line-height: 1.35;
}

.metric-hint {
  overflow: hidden;
  color: var(--text-muted);
  font-size: 11.5px;
  line-height: 1.45;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.center-body {
  min-height: 320px;
  padding: 20px 22px 24px;
  background: var(--bg-elevated);
  border: 1px solid var(--border-subtle);
  border-radius: 12px;
}

.center-tabs {
  :deep(.ui-tabs__nav) {
    margin-bottom: 22px;
  }
}

@media (max-width: 1150px) {
  .metric-grid {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

@media (max-width: 760px) {
  .center-head {
    flex-direction: column;
  }

  .metric-grid {
    grid-template-columns: 1fr;
  }

  .center-body {
    padding: 14px 12px 18px;
  }
}

@media (max-width: 600px) {
  .center-body {
    padding: 12px 10px 16px;
  }

  .center-tabs :deep(.ui-tabs__nav) {
    gap: 12px;
    margin-bottom: 12px;
  }

  .center-tabs :deep(.ui-tabs__tab) {
    font-size: 12.5px;
  }
}
</style>
