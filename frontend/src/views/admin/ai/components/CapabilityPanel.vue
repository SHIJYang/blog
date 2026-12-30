<template>
  <div class="capability-panel">
    <!-- 人设性格库 -->
    <section class="panel-section">
      <div class="section-heading">
        <div>
          <h3>AI 人设性格</h3>
        </div>
        <div class="section-heading__side">
          <UiverseCtaButton
            :loading="savingPersonas"
            @click="openPersonaDialog()"
          >
            新增人设
          </UiverseCtaButton>
        </div>
      </div>

      <div class="persona-grid">
        <article
          v-for="persona in personaSettings.personas"
          :key="persona.code"
          class="persona-card"
          :class="{
            'is-default': persona.code === personaSettings.defaultCode,
            'is-disabled': !persona.enabled
          }"
        >
          <header class="persona-card__head">
            <div class="persona-card__title">
              <div class="persona-card__name-row">
                <strong>{{ persona.name }}</strong>
                <UiTag
                  v-if="persona.code === personaSettings.defaultCode"
                  size="small"
                  type="warning"
                  effect="plain"
                >
                  默认
                </UiTag>
              </div>
            </div>
            <UiSwitch
              :model-value="persona.enabled"
              :disabled="persona.code === personaSettings.defaultCode || savingPersonas"
              @change="(value) => togglePersona(persona, value)"
            />
          </header>

          <p class="persona-card__desc">{{ persona.description || '—' }}</p>
          <p class="persona-card__prompt">{{ persona.prompt }}</p>

          <footer class="persona-card__foot">
            <code>{{ persona.code }}</code>
            <div class="persona-card__actions">
              <UiButton
                v-if="persona.code !== personaSettings.defaultCode"
                size="small"
                text
                :disabled="!persona.enabled || savingPersonas"
                @click="setDefaultPersona(persona)"
              >
                设为默认
              </UiButton>
              <UiButton
                size="small"
                text
                :icon="Edit"
                :disabled="savingPersonas"
                @click="openPersonaDialog(persona)"
              >
                编辑
              </UiButton>
              <UiButton
                size="small"
                text
                type="danger"
                :disabled="
                  persona.code === personaSettings.defaultCode ||
                  personaSettings.personas.length <= 1 ||
                  savingPersonas
                "
                @click="removePersona(persona)"
              >
                删除
              </UiButton>
            </div>
          </footer>
        </article>
      </div>
    </section>

    <!-- Skill -->
    <section class="panel-section">
      <div class="section-heading">
        <div>
          <h3>Skill 能力</h3>
        </div>
        <div class="section-heading__side">
          <UiverseCtaButton
            :loading="savingSettings"
            :disabled="!settingsDirty"
            @click="saveSettings"
          >
            保存配置
          </UiverseCtaButton>
        </div>
      </div>

      <div v-if="!props.config" class="panel-loading">
        <UiSkeleton :rows="5" animated />
      </div>
      <div v-else class="skill-grid">
        <article
          v-for="skill in skills"
          :key="skill.code"
          class="skill-card"
          :class="{ 'is-disabled': !skill.enabled }"
        >
          <header class="skill-card__head">
            <div class="skill-card__title">
              <strong>{{ skill.name }}</strong>
              <code>{{ skill.code }}</code>
            </div>
            <UiSwitch
              v-model="skill.enabled"
              inline-prompt
              active-text="开"
              inactive-text="关"
            />
          </header>

          <p class="skill-card__desc">{{ skill.description }}</p>

          <div class="skill-card__meta">
            <span class="meta-item">输出 {{ skill.outputMode }}</span>
            <span class="meta-item">
              {{ skill.activePrompt ? `Prompt v${skill.activePrompt.version}` : '默认 Prompt' }}
            </span>
          </div>

          <div class="skill-card__tools">
            <template v-if="skill.defaultTools.length > 0">
              <div class="tools-label">允许调用的只读工具</div>
              <UiCheckboxGroup v-model="skill.allowedTools" class="tool-checks">
                <UiCheckbox
                  v-for="tool in tools"
                  :key="tool.name"
                  :value="tool.name"
                  :disabled="!tool.enabled"
                >
                  {{ toolLabel(tool) }}
                </UiCheckbox>
              </UiCheckboxGroup>
            </template>
            <span v-else class="muted">该 Skill 不调用工具</span>
          </div>

          <footer class="skill-card__foot">
            <UiButton size="small" :icon="Edit" @click="openPromptDialog(skill)">
              编辑 Prompt
            </UiButton>
          </footer>
        </article>
      </div>
    </section>

    <!-- 工具 -->
    <section class="panel-section">
      <div class="section-heading">
        <div>
          <h3>只读工具</h3>
        </div>
      </div>

      <div class="tool-list">
        <div
          v-for="tool in tools"
          :key="tool.name"
          class="tool-row"
          :class="{ 'is-disabled': !tool.enabled }"
        >
          <div class="tool-row__main">
            <code class="tool-name">{{ tool.name }}</code>
            <span class="tool-desc">{{ tool.description }}</span>
          </div>
          <div class="tool-row__side">
            <UiSwitch
              v-model="tool.enabled"
              inline-prompt
              active-text="开"
              inactive-text="关"
            />
          </div>
        </div>
      </div>
    </section>

    <!-- Prompt 版本发布 -->
    <UiDialog
      v-model="promptDialog.visible"
      :title="`编辑 Prompt · ${promptDialog.skill?.name || ''}`"
      width="780px"
      destroy-on-close
    >
      <template v-if="promptDialog.skill">
        <div class="prompt-meta">
          <span v-if="promptDialog.skill.activePrompt">
            当前 v{{ promptDialog.skill.activePrompt.version }}
          </span>
          <span v-else>内置默认</span>
        </div>
        <UiInput
          v-model="promptDialog.content"
          type="textarea"
          :rows="16"
          maxlength="8000"
          show-word-limit
          resize="vertical"
          class="prompt-editor"
        />
      </template>
      <template #footer>
        <UiButton @click="promptDialog.visible = false">取消</UiButton>
        <UiverseCtaButton
          :loading="savingPrompt"
          @click="saveSkillPrompt"
        >
          保存并发布
        </UiverseCtaButton>
      </template>
    </UiDialog>

    <!-- 新增 / 编辑人设 -->
    <UiDialog
      v-model="personaDialog.visible"
      :title="personaDialog.isEdit ? '编辑人设' : '新增人设'"
      width="680px"
      destroy-on-close
    >
      <UiForm label-position="top">
        <div class="form-grid">
          <UiFormItem label="人设编码" required>
            <UiInput
              v-model="personaDialog.form.code"
              :disabled="personaDialog.isEdit"
              maxlength="32"
              placeholder="如 rational"
            />
          </UiFormItem>
          <UiFormItem label="人设名称" required>
            <UiInput
              v-model="personaDialog.form.name"
              maxlength="30"
              placeholder="如 知性顾问"
            />
          </UiFormItem>
        </div>
        <UiFormItem label="描述">
          <UiInput
            v-model="personaDialog.form.description"
            maxlength="200"
            show-word-limit
            placeholder="人设描述"
          />
        </UiFormItem>
        <UiFormItem label="人设提示词" required>
          <UiInput
            v-model="personaDialog.form.prompt"
            type="textarea"
            :rows="9"
            maxlength="4000"
            show-word-limit
            class="prompt-editor"
            placeholder="语气、表达方式与边界"
          />
        </UiFormItem>
        <UiFormItem label="启用">
          <UiSwitch v-model="personaDialog.form.enabled" />
        </UiFormItem>
      </UiForm>
      <template #footer>
        <UiButton @click="personaDialog.visible = false">取消</UiButton>
        <UiverseCtaButton
          :loading="savingPersonas"
          @click="savePersona"
        >
          保存人设
        </UiverseCtaButton>
      </template>
    </UiDialog>
  </div>
</template>

<script setup>
import { computed, reactive, ref, watch } from 'vue'
import { UiMessage, UiMessageBox } from '@/components/ui/feedback'
import { Edit, Plus } from '@/components/ui/icons'
import UiverseCtaButton from '@/components/uiverse/UiverseCtaButton.vue'
import { createAiPrompt, getAiAgentConfig, saveAiAgentConfig } from '@/api/aiAgent'

const props = defineProps({
  config: {
    type: Object,
    default: null
  }
})
const emit = defineEmits(['changed'])

const savingPersonas = ref(false)
const savingSettings = ref(false)
const savingPrompt = ref(false)

const personaSettings = reactive({
  defaultCode: '',
  personas: []
})
const skills = ref([])
const tools = ref([])
const savedSettings = ref('')

const promptDialog = reactive({
  visible: false,
  skill: null,
  content: ''
})
const personaDialog = reactive({
  visible: false,
  isEdit: false,
  originalCode: '',
  form: {
    code: '',
    name: '',
    tagline: '',
    description: '',
    prompt: '',
    enabled: true
  }
})

const TOOL_LABELS = {
  search_memories: '检索记忆',
  list_recent_memories: '近期记忆',
  search_ideas: '检索想法'
}

function toolLabel(tool) {
  const base = TOOL_LABELS[tool.name] ? `${TOOL_LABELS[tool.name]}（${tool.name}）` : tool.name
  return tool.enabled ? base : `${base} · 已停用`
}

function serializeSettings(list, toolList) {
  return JSON.stringify({
    skills: list.map((item) => ({
      code: item.code,
      enabled: item.enabled,
      allowedTools: item.allowedTools
    })),
    tools: toolList.map((item) => ({ name: item.name, enabled: item.enabled }))
  })
}

function applyConfig(config) {
  if (!config) return
  const personas = config.personas || {}
  personaSettings.defaultCode = personas.defaultCode || 'shiguang'
  personaSettings.personas = (personas.personas || []).map((persona) => ({ ...persona }))
  tools.value = (config.tools || []).map((tool) => ({ ...tool }))
  skills.value = (config.skills || []).map((skill) => ({
    ...skill,
    allowedTools: [...(skill.allowedTools || [])]
  }))
  savedSettings.value = serializeSettings(skills.value, tools.value)
}

watch(
  () => props.config,
  (value) => applyConfig(value),
  { immediate: true, deep: false }
)

const settingsDirty = computed(
  () => serializeSettings(skills.value, tools.value) !== savedSettings.value
)

async function reload() {
  const config = await getAiAgentConfig()
  applyConfig(config)
  emit('changed', config)
}

async function persistPersonas(nextPersonas, defaultCode, message) {
  savingPersonas.value = true
  try {
    const config = await saveAiAgentConfig({
      personas: {
        defaultCode,
        personas: nextPersonas.map((persona) => ({
          code: persona.code,
          name: persona.name,
          tagline: persona.tagline || '',
          description: persona.description || '',
          prompt: persona.prompt,
          enabled: persona.enabled !== false
        }))
      }
    })
    applyConfig(config)
    emit('changed', config)
    if (message) UiMessage.success(message)
    return true
  } catch {
    return false
  } finally {
    savingPersonas.value = false
  }
}

async function togglePersona(persona, value) {
  if (persona.code === personaSettings.defaultCode && !value) {
    UiMessage.warning('默认人设不能停用，请先切换默认人设')
    return
  }
  const next = personaSettings.personas.map((item) =>
    item.code === persona.code ? { ...item, enabled: value } : { ...item }
  )
  await persistPersonas(next, personaSettings.defaultCode, value ? '人设已启用' : '人设已停用')
}

async function setDefaultPersona(persona) {
  await persistPersonas(
    personaSettings.personas.map((item) => ({ ...item })),
    persona.code,
    `已将「${persona.name}」设为默认人设`
  )
}

async function removePersona(persona) {
  if (persona.code === personaSettings.defaultCode) return
  try {
    await UiMessageBox.confirm(`删除人设「${persona.name}」？已选择该人设的用户会回退到默认人设。`, '删除人设', {
      confirmButtonText: '删除',
      cancelButtonText: '取消',
      type: 'warning'
    })
  } catch {
    return
  }
  const next = personaSettings.personas.filter((item) => item.code !== persona.code)
  await persistPersonas(next, personaSettings.defaultCode, '人设已删除')
}

function openPersonaDialog(persona = null) {
  if (persona) {
    personaDialog.isEdit = true
    personaDialog.originalCode = persona.code
    Object.assign(personaDialog.form, {
      code: persona.code,
      name: persona.name,
      tagline: persona.tagline || '',
      description: persona.description || '',
      prompt: persona.prompt || '',
      enabled: persona.enabled !== false
    })
  } else {
    personaDialog.isEdit = false
    personaDialog.originalCode = ''
    Object.assign(personaDialog.form, {
      code: '',
      name: '',
      tagline: '',
      description: '',
      prompt: '',
      enabled: true
    })
  }
  personaDialog.visible = true
}

async function savePersona() {
  const form = personaDialog.form
  const code = form.code.trim().toLowerCase()
  if (!/^[a-z0-9_-]{2,32}$/.test(code)) {
    UiMessage.warning('人设编码需为 2-32 位小写字母、数字、下划线或短横线')
    return
  }
  if (!form.name.trim()) {
    UiMessage.warning('请填写人设名称')
    return
  }
  if (!form.prompt.trim()) {
    UiMessage.warning('请填写人设提示词')
    return
  }
  const existsOther = personaSettings.personas.some(
    (item) => item.code === code && item.code !== personaDialog.originalCode
  )
  if (existsOther) {
    UiMessage.warning('人设编码已存在')
    return
  }
  const nextPersona = {
    code,
    name: form.name.trim(),
    tagline: form.tagline.trim(),
    description: form.description.trim(),
    prompt: form.prompt.trim(),
    enabled: form.enabled !== false
  }
  if (personaDialog.isEdit && code === personaSettings.defaultCode && !nextPersona.enabled) {
    UiMessage.warning('默认人设不能停用，请先切换默认人设')
    return
  }
  const nextList = personaDialog.isEdit
    ? personaSettings.personas.map((item) =>
        item.code === personaDialog.originalCode ? nextPersona : { ...item }
      )
    : [...personaSettings.personas, nextPersona]
  const ok = await persistPersonas(
    nextList,
    personaSettings.defaultCode,
    personaDialog.isEdit ? '人设已更新' : '人设已新增'
  )
  if (ok) personaDialog.visible = false
}

async function saveSettings() {
  savingSettings.value = true
  try {
    const config = await saveAiAgentConfig({
      skills: skills.value.map((skill) => ({
        code: skill.code,
        enabled: skill.enabled,
        allowedTools: skill.allowedTools
      })),
      tools: tools.value.map((tool) => ({ name: tool.name, enabled: tool.enabled }))
    })
    applyConfig(config)
    emit('changed', config)
    UiMessage.success('Skill / 工具配置已保存')
  } catch {
    // 拦截器已统一提示
  } finally {
    savingSettings.value = false
  }
}

function openPromptDialog(skill) {
  promptDialog.skill = skill
  promptDialog.content = skill.activePrompt?.content || skill.defaultPrompt || ''
  promptDialog.visible = true
}

async function saveSkillPrompt() {
  const skill = promptDialog.skill
  if (!skill) return
  const content = promptDialog.content.trim()
  if (!content) {
    UiMessage.warning('Prompt 内容不能为空')
    return
  }
  savingPrompt.value = true
  try {
    await createAiPrompt({
      scene: skill.scene,
      content,
      remark: `管理后台 · ${skill.name}`,
      activate: true
    })
    UiMessage.success('Prompt 已发布并生效')
    promptDialog.visible = false
    await reload()
  } catch {
    // 拦截器已统一提示
  } finally {
    savingPrompt.value = false
  }
}
</script>

<style scoped lang="scss">
.capability-panel {
  display: flex;
  flex-direction: column;
  gap: 28px;
}

.panel-section {
  display: flex;
  flex-direction: column;
  gap: 12px;
}

.section-heading {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: 10px 14px;

  h3 {
    margin: 0;
    color: var(--text-primary);
    font-family: var(--font-display);
    font-size: 1.1rem;
    font-weight: 600;
  }
}

.section-heading__side {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-shrink: 0;
}

.persona-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 10px;
}

.persona-card {
  display: flex;
  flex-direction: column;
  gap: 8px;
  padding: 14px;
  background: var(--bg-elevated);
  border: 1px solid var(--border-subtle);
  border-radius: 10px;
  transition: border-color 0.18s ease, opacity 0.18s ease;

  &:hover {
    border-color: var(--border);
  }

  &.is-default {
    border-color: color-mix(in srgb, var(--accent) 45%, var(--border));
    box-shadow: inset 0 2px 0 var(--accent);
  }

  &.is-disabled {
    background: color-mix(in srgb, var(--bg-elevated) 45%, var(--surface));
  }

  &.is-disabled .persona-card__title,
  &.is-disabled .persona-card__desc,
  &.is-disabled .persona-card__prompt {
    opacity: 0.58;
  }
}

.persona-card__head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 12px;
}

.persona-card__title {
  display: flex;
  flex-direction: column;
  gap: 3px;
  min-width: 0;
}

.persona-card__name-row {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 8px;

  strong {
    color: var(--text-primary);
    font-size: 14px;
    font-weight: 600;
  }
}

.persona-card__desc {
  margin: 0;
  color: var(--text-secondary);
  font-size: 12px;
  line-height: 1.6;
}

.persona-card__prompt {
  display: -webkit-box;
  margin: 0;
  padding: 9px 11px;
  overflow: hidden;
  color: var(--text-muted);
  font-family: var(--font-mono);
  font-size: 11px;
  line-height: 1.55;
  background: color-mix(in srgb, var(--surface) 48%, transparent);
  border-radius: 6px;
  -webkit-line-clamp: 3;
  -webkit-box-orient: vertical;
  white-space: pre-wrap;
}

.persona-card__foot {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 10px;
  margin-top: auto;
  padding-top: 10px;
  border-top: 1px solid var(--border-subtle);

  code {
    overflow: hidden;
    color: var(--text-muted);
    font-family: var(--font-mono);
    font-size: 11px;
    text-overflow: ellipsis;
    white-space: nowrap;
  }
}

.persona-card__actions {
  display: flex;
  align-items: center;
  flex-shrink: 0;
}

.form-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 0 14px;
}

.panel-loading {
  padding: 10px 0;
}

.skill-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 10px;
}

.skill-card {
  display: flex;
  flex-direction: column;
  gap: 8px;
  padding: 14px;
  background: var(--bg-elevated);
  border: 1px solid var(--border-subtle);
  border-radius: 10px;
  transition: border-color 0.18s ease, opacity 0.18s ease;

  &:hover {
    border-color: var(--border);
  }

  &.is-disabled {
    background: color-mix(in srgb, var(--bg-elevated) 45%, var(--surface));
  }

  &.is-disabled .skill-card__title,
  &.is-disabled .skill-card__desc {
    opacity: 0.6;
  }
}

.skill-card__head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 12px;
}

.skill-card__title {
  display: flex;
  flex-direction: column;
  gap: 3px;
  min-width: 0;

  strong {
    color: var(--text-primary);
    font-size: 14px;
    font-weight: 600;
  }

  code {
    overflow: hidden;
    color: var(--text-muted);
    font-family: var(--font-mono);
    font-size: 11px;
    text-overflow: ellipsis;
    white-space: nowrap;
  }
}

.skill-card__desc {
  margin: 0;
  color: var(--text-secondary);
  font-size: 12.5px;
  line-height: 1.6;
}

.skill-card__meta {
  display: flex;
  flex-wrap: wrap;
  gap: 6px 10px;
  color: var(--text-muted);
  font-size: 11px;
}

.skill-card__tools {
  padding-top: 10px;
  border-top: 1px dashed var(--border-subtle);
}

.tools-label {
  margin-bottom: 6px;
  color: var(--text-muted);
  font-size: 11px;
}

.tool-checks {
  display: flex;
  flex-wrap: wrap;
  gap: 2px 12px;

  :deep(.ui-checkbox) {
    height: 26px;
    margin-right: 0;
    font-size: 12px;
    font-weight: 400;
  }

  :deep(.ui-checkbox__label) {
    padding-left: 6px;
    font-size: 12px;
  }
}

.skill-card__foot {
  display: flex;
  align-items: center;
  justify-content: flex-end;
  gap: 12px;
  margin-top: auto;
  padding-top: 8px;
  border-top: 1px solid var(--border-subtle);
}

.muted {
  color: var(--text-muted);
  font-size: 12px;
}

.tool-list {
  display: flex;
  flex-direction: column;
  overflow: hidden;
  background: var(--bg-elevated);
  border: 1px solid var(--border-subtle);
  border-radius: 10px;
}

.tool-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 16px;
  padding: 11px 14px;
  border-bottom: 1px solid var(--border-subtle);
  transition: background-color 0.15s ease;

  &:last-child {
    border-bottom: none;
  }

  &:hover {
    background: color-mix(in srgb, var(--surface) 42%, transparent);
  }

  &.is-disabled .tool-row__main {
    opacity: 0.55;
  }
}

.tool-row__main {
  display: flex;
  flex-direction: column;
  gap: 4px;
  min-width: 0;
}

.tool-name {
  color: var(--text-primary);
  font-family: var(--font-mono);
  font-size: 12.5px;
}

.tool-desc {
  color: var(--text-secondary);
  font-size: 12px;
  line-height: 1.55;
}

.tool-row__side {
  display: flex;
  align-items: center;
  gap: 12px;
  flex-shrink: 0;
}

.prompt-meta {
  display: flex;
  flex-wrap: wrap;
  gap: 6px 16px;
  margin-bottom: 10px;
  color: var(--text-muted);
  font-size: 12px;
}

.prompt-editor :deep(textarea.ui-input__inner) {
  padding: 12px 14px;
  font-family: var(--font-mono);
  font-size: 12px;
  line-height: 1.65;
}

@media (max-width: 1080px) {
  .skill-grid,
  .persona-grid {
    grid-template-columns: 1fr;
  }
}

@media (max-width: 600px) {
  .section-heading__side {
    width: 100%;
  }
}

@media (max-width: 760px) {
  .section-heading,
  .tool-row,
  .persona-card__foot {
    flex-direction: column;
    align-items: stretch;
  }

  .section-heading__side,
  .tool-row__side {
    justify-content: space-between;
  }

  .persona-card__head {
    align-items: flex-start;
  }

  .form-grid {
    grid-template-columns: 1fr;
  }
}
</style>
