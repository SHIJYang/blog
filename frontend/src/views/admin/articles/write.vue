<template>
  <div class="write-page-container" v-loading="pageLoading">
    <!-- 顶部状态与操作栏 -->
    <header class="write-header">
      <div class="header-left">
        <UiButton link :icon="ArrowLeft" @click="goBack">返回列表</UiButton>
      </div>
      <div class="header-right">
        <UiButton :loading="submitLoading" @click="handleSave(0)">保存草稿</UiButton>
        <UiverseCtaButton :loading="submitLoading" @click="handleSave(1)">发布文章</UiverseCtaButton>
      </div>
    </header>

    <!-- 沉浸式编辑主体区 -->
    <div class="write-body">
      <UiForm ref="formRef" :model="form" :rules="rules" label-position="top" class="write-form">
        <UiRow :gutter="24">
          <!-- 左侧：文章核心内容 -->
          <UiCol :span="17" :xs="24" :sm="17" class="editor-main-col">
            <!-- 沉浸式无边框标题输入 -->
            <UiFormItem prop="title" class="title-form-item">
              <UiInput
                v-model="form.title"
                class="immersive-title-input"
                placeholder="标题"
                :maxlength="100"
              />
            </UiFormItem>

            <!-- AiEditor 富文本编辑器 -->
            <div class="editor-wrapper">
              <AiEditor ref="aiEditorRef" v-model="form.content" placeholder="正文" />
            </div>
          </UiCol>

          <!-- 右侧：文章属性设置面板 -->
          <UiCol :span="7" :xs="24" :sm="7" class="editor-sidebar-col">
            <div class="sidebar-inner-card">
              <h3 class="panel-title">文章配置</h3>

              <UiFormItem label="文章摘要" prop="summary">
                <UiInput v-model="form.summary" type="textarea" :rows="4" placeholder="可选，默认截取正文" maxlength="200"
                  show-word-limit />
              </UiFormItem>

              <UiFormItem label="封面图片 URL" prop="coverImage">
                <UiInput v-model="form.coverImage" placeholder="封面图片 URL" clearable />
              </UiFormItem>

              <UiFormItem label="所属分类" prop="categoryIds">
                <UiSelect v-model="form.categoryIds" multiple placeholder="分类" style="width: 100%;">
                  <UiOption v-for="item in categoryOptions" :key="item.id" :label="item.name" :value="item.id" />
                </UiSelect>
              </UiFormItem>

              <UiFormItem label="文章标签" prop="tagIds">
                <UiSelect v-model="form.tagIds" multiple placeholder="标签" style="width: 100%;">
                  <UiOption v-for="item in tagOptions" :key="item.id" :label="item.name" :value="item.id" />
                </UiSelect>
              </UiFormItem>

              <UiFormItem label="是否允许评论" prop="allowComment">
                <UiRadioGroup v-model="form.allowComment">
                  <UiRadio :value="1">允许评论</UiRadio>
                  <UiRadio :value="0">禁止评论</UiRadio>
                </UiRadioGroup>
              </UiFormItem>
            </div>
          </UiCol>
        </UiRow>
      </UiForm>
    </div>
  </div>
</template>

<script setup>
import { ref, reactive, onMounted } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { UiMessage, UiMessageBox } from '@/components/ui/feedback'
import { ArrowLeft } from '@/components/ui/icons'
import UiverseCtaButton from '@/components/uiverse/UiverseCtaButton.vue'

import AiEditor from '@/components/AiEditor.vue'
import { useArticleStore } from '@/stores/article'
import { storeToRefs } from 'pinia'

const route = useRoute()
const router = useRouter()
const articleStore = useArticleStore()

const formRef = ref(null)
const aiEditorRef = ref(null)
const pageLoading = ref(false)
const submitLoading = ref(false)

const { publicCategories: categoryOptions, publicTags: tagOptions } = storeToRefs(articleStore)

const form = reactive({
  id: null,
  title: '',
  content: '',
  summary: '',
  coverImage: '',
  status: 1,
  allowComment: 1,
  categoryIds: [],
  tagIds: []
})

const rules = {
  title: [{ required: true, message: '请填写文章标题', trigger: 'blur' }]
}

const initArticleData = async () => {
  const id = route.query.id
  if (!id) return

  pageLoading.value = true
  try {
    const detail = await articleStore.fetchArticleById(id)
    if (detail) {
      form.id = detail.id
      form.title = detail.title
      form.content = detail.content
      form.summary = detail.summary || ''
      form.coverImage = detail.coverImage || ''
      form.status = detail.status
      form.allowComment = detail.allowComment
      form.categoryIds = (detail.categories || []).map(c => c.id)
      form.tagIds = (detail.tags || []).map(t => t.id)
    }
  } catch (error) {
    UiMessage.error('文章数据加载失败')
  } finally {
    pageLoading.value = false
  }
}

const handleSave = (status) => {
  if (!form.title.trim()) {
    UiMessage.warning('请输入文章标题')
    return
  }

  // 优先从 AiEditor 实例取最新 HTML
  const editorHtml = aiEditorRef.value?.getHtml() || ''
  if (editorHtml.trim() === '' || editorHtml.trim() === '<p></p>') {
    UiMessage.warning('文章内容不能为空')
    return
  }
  form.content = editorHtml

  formRef.value?.validate(async (valid) => {
    if (!valid) return
    submitLoading.value = true
    form.status = status

    // 只提交有意义的字段：新增时不要带 id: null，否则后端参数校验会当成"id 不是数字"直接拒收
    const payload = {
      title: form.title,
      content: form.content,
      summary: form.summary,
      coverImage: form.coverImage,
      status,
      allowComment: form.allowComment,
      categoryIds: form.categoryIds,
      tagIds: form.tagIds
    }
    if (form.id) payload.id = form.id

    try {
      if (form.id) {
        await articleStore.editArticle(payload)
        UiMessage.success(status === 1 ? '文章更新并发布成功' : '草稿保存成功')
      } else {
        await articleStore.addArticle(payload)
        UiMessage.success(status === 1 ? '文章发表成功' : '草稿保存成功')
      }

      router.push({ name: 'AdminArticles' })
    } catch (error) {
      console.error(error)
    } finally {
      submitLoading.value = false
    }
  })
}

const goBack = () => {
  if (form.title.trim() || form.content.trim()) {
    UiMessageBox.confirm('未保存的数据将会丢失，确定要返回吗？', '提示', {
      confirmButtonText: '确定',
      cancelButtonText: '取消',
      type: 'warning'
    }).then(() => {
      router.back()
    }).catch(() => { })
  } else {
    router.back()
  }
}

onMounted(async () => {
  await initArticleData()
})
</script>

<style scoped lang="scss">
.write-page-container {
  display: flex;
  flex-direction: column;
  height: 100vh;
  background-color: var(--bg);
  overflow: hidden;
}

.write-header {
  height: 60px;
  background-color: var(--bg-elevated);
  border-bottom: 1px solid var(--border-subtle);
  padding: 0 24px;
  display: flex;
  align-items: center;
  justify-content: space-between;
  z-index: 10;

  .header-left {
    display: flex;
    align-items: center;
    gap: 12px;
  }

  .editor-status-text {
    font-size: 12px;
    color: var(--text-muted);
    font-weight: 500;
  }
}

.write-body {
  flex: 1;
  overflow: hidden;
  padding: 24px;
}

.write-form {
  height: 100%;
}

.write-form :deep(.ui-row) {
  height: 100%;
}

.editor-main-col {
  height: 100%;
  display: flex;
  flex-direction: column;
  gap: 16px;
  overflow-y: auto;
  padding-right: 12px;

  .title-form-item {
    margin-bottom: 0;
  }

  .immersive-title-input {
    width: 100%;
    padding: 8px 0;
    border: none;
    border-bottom: 2px solid transparent;
    border-radius: 0;
    background: transparent;
    box-shadow: none;
    transition: border-color 0.3s;

    &.is-focus {
      border-color: var(--border-subtle);
      box-shadow: none;
    }

    :deep(.ui-input__inner) {
      height: auto;
      font-size: 28px;
      font-weight: 600;
      line-height: 1.35;
      color: var(--text-primary);

      &::placeholder {
        color: var(--border);
      }
    }
  }
}

// 编辑器包裹容器 —— 关键：让 AiEditor 填满剩余空间
.editor-wrapper {
  background-color: var(--bg-elevated);
  border-radius: 12px;
  border: 1px solid var(--border-subtle);
  min-height: 0; // 防止 flex 子元素溢出
  flex: 1;
  overflow: hidden; // AiEditor 内部自带滚动条
}

.editor-sidebar-col {
  height: 100%;
  overflow-y: auto;
}

.write-header .header-right {
  display: flex;
  align-items: center;
  gap: 8px;
}

@media (max-width: 960px) {
  .write-page-container {
    height: auto;
    min-height: 100vh;
    overflow: visible;
  }

  .write-header {
    height: auto;
    min-height: 56px;
    padding: 12px 16px;
    flex-wrap: wrap;
    gap: 8px;
    position: sticky;
    top: 0;
  }

  .write-body {
    overflow: visible;
    padding: 16px 12px 24px;
  }

  .write-form,
  .write-form :deep(.ui-row) {
    height: auto;
  }

  .editor-main-col,
  .editor-sidebar-col {
    height: auto;
    overflow: visible;
    padding-right: 0;
  }

  .editor-wrapper {
    min-height: 380px;
  }

  .sidebar-inner-card {
    padding: 16px;
  }
}

@media (max-width: 520px) {
  .write-header .header-right {
    width: 100%;
  }

  .write-header .header-right .ui-btn {
    flex: 1;
    padding: 0 12px;
  }
}

.sidebar-inner-card {
  background-color: var(--bg-elevated);
  border-radius: 12px;
  border: 1px solid var(--border-subtle);
  padding: 24px;

  .panel-title {
    font-size: 15px;
    font-weight: 700;
    color: var(--text-primary);
    margin-top: 0;
    margin-bottom: 16px;
    padding-bottom: 8px;
    border-bottom: 1px solid var(--bg);
  }
}

@media (max-width: 960px) {
  .sidebar-inner-card {
    padding: 16px;
  }
}
</style>