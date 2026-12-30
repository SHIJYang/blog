<template>
  <form
    class="ui-form"
    :class="[attrs.class, { 'ui-form--top': labelPosition === 'top' }]"
    :style="attrs.style"
    @submit.prevent
  >
    <slot />
  </form>
</template>

<script setup>
import { provide, reactive, useAttrs } from 'vue'

defineOptions({ inheritAttrs: false })
const props = defineProps({
  model: { type: Object, default: () => ({}) },
  rules: { type: Object, default: () => ({}) },
  labelWidth: { type: [String, Number], default: 'auto' },
  labelPosition: { type: String, default: 'right' },
  showMessage: { type: Boolean, default: true }
})
const attrs = useAttrs()
const fields = reactive(new Map())
const initial = new Map()
const errors = reactive({})

function registerField(prop, field) {
  if (!prop) return
  fields.set(prop, field)
  if (!initial.has(prop)) {
    const value = props.model?.[prop]
    initial.set(prop, Array.isArray(value) ? [...value] : value)
  }
}
function unregisterField(prop) {
  if (prop) fields.delete(prop)
}

function isEmpty(value) {
  if (value === undefined || value === null) return true
  if (typeof value === 'string') return value.trim() === ''
  if (Array.isArray(value)) return value.length === 0
  return false
}

async function runRule(rule, value) {
  if (rule.required && isEmpty(value)) return rule.message || '此项为必填项'
  if (!rule.required && isEmpty(value)) return ''
  if (rule.type === 'email') {
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(String(value))) return rule.message || '邮箱格式不正确'
  }
  if (rule.type === 'url') {
    try {
      const parsed = new URL(String(value))
      if (!/^https?:$/.test(parsed.protocol)) return rule.message || '请输入正确的URL格式'
    } catch {
      return rule.message || '请输入正确的URL格式'
    }
  }
  if (rule.min !== undefined && String(value).length < rule.min) return rule.message || `长度不能少于 ${rule.min}`
  if (rule.max !== undefined && String(value).length > rule.max) return rule.message || `长度不能超过 ${rule.max}`
  if (rule.pattern instanceof RegExp && !rule.pattern.test(String(value))) return rule.message || '格式不正确'
  if (typeof rule.validator === 'function') {
    try {
      const result = await new Promise((resolve, reject) => {
        const callback = (err) => {
          if (err) reject(err instanceof Error ? err : new Error(String(err)))
          else resolve(true)
        }
        const returned = rule.validator(rule, value, callback, props.model)
        if (returned === false) reject(new Error(rule.message || '校验失败'))
        else if (returned && typeof returned.then === 'function') {
          returned.then((v) => { if (v !== false) resolve(true) }).catch(reject)
        } else if (rule.validator.length < 3) {
          resolve(true)
        }
      })
      if (result !== true) return String(result || rule.message || '校验失败')
    } catch (err) {
      return err?.message || rule.message || '校验失败'
    }
  }
  return ''
}

async function validateField(prop) {
  const field = fields.get(prop)
  if (!field) return true
  const value = props.model?.[prop]
  const ruleList = field.rules?.length ? field.rules : props.rules?.[prop] || []
  for (const rule of ruleList) {
    const msg = await runRule(rule, value)
    if (msg) {
      errors[prop] = msg
      return false
    }
  }
  delete errors[prop]
  return true
}

function validate(callback) {
  const propsToCheck = [...fields.keys()]
  return Promise.all(propsToCheck.map((p) => validateField(p))).then((results) => {
    const valid = results.every(Boolean)
    if (typeof callback === 'function') {
      callback(valid)
      return valid
    }
    if (!valid) return Promise.reject(new Error('表单校验失败'))
    return true
  })
}

function resetFields() {
  for (const [prop] of fields) {
    if (props.model && initial.has(prop)) {
      const v = initial.get(prop)
      props.model[prop] = Array.isArray(v) ? [...v] : v
    }
    delete errors[prop]
  }
}
function clearValidate() {
  for (const key of Object.keys(errors)) delete errors[key]
}
function validateFieldPublic(prop) {
  return validateField(prop)
}

provide('uiForm', {
  model: props.model,
  rules: props.rules,
  errors,
  labelWidth: props.labelWidth,
  labelPosition: props.labelPosition,
  registerField,
  unregisterField,
  validateField: validateFieldPublic
})
defineExpose({ validate, resetFields, clearValidate, validateField: validateFieldPublic, fields })
</script>
