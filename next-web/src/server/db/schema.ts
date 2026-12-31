import {
  bigint,
  integer,
  jsonb,
  pgTable,
  primaryKey,
  real,
  smallint,
  text,
  timestamp,
  varchar,
  vector,
} from 'drizzle-orm/pg-core'
import { sql } from 'drizzle-orm'
import type { WorkbenchAsset, WorkbenchRepoMeta } from '../services/workbench/types'

/**
 * 数据库结构唯一真源仍是 backend/src/main/resources/db/migration。
 * 这里只映射新后端用到的表，列名/类型与 V1 + V2 保持一致，不做迁移。
 */

export const sysUser = pgTable('sys_user', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  username: varchar('username', { length: 50 }).notNull(),
  password: varchar('password', { length: 100 }).notNull(),
  nickname: varchar('nickname', { length: 50 }).notNull(),
  email: varchar('email', { length: 100 }).notNull(),
  avatar: varchar('avatar', { length: 255 }),
  role: varchar('role', { length: 20 }).notNull().default('READER'),
  status: smallint('status').notNull().default(1),
  // V4：登录审计与失败锁定（与封存 PIN 的 pin_failed_count 互不影响）
  lastLoginTime: timestamp('last_login_time', { withTimezone: true }),
  lastLoginIp: varchar('last_login_ip', { length: 64 }),
  loginFailedCount: smallint('login_failed_count').notNull().default(0),
  loginLockedUntil: timestamp('login_locked_until', { withTimezone: true }),
  privacyPinHash: varchar('privacy_pin_hash', { length: 100 }),
  pinFailedCount: smallint('pin_failed_count').notNull().default(0),
  pinLockedUntil: timestamp('pin_locked_until', { withTimezone: true }),
  pinUpdatedAt: timestamp('pin_updated_at', { withTimezone: true }),
  isDeleted: smallint('is_deleted').notNull().default(0),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
  updateTime: timestamp('update_time', { withTimezone: true }).notNull().defaultNow(),
})

export const blogArticle = pgTable('blog_article', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  authorId: bigint('author_id', { mode: 'number' }).notNull(),
  title: varchar('title', { length: 150 }).notNull(),
  content: text('content').notNull(),
  summary: varchar('summary', { length: 500 }),
  coverImage: varchar('cover_image', { length: 255 }),
  status: smallint('status').notNull().default(1),
  views: integer('views').notNull().default(0),
  allowComment: smallint('allow_comment').notNull().default(1),
  sourceMemoryId: bigint('source_memory_id', { mode: 'number' }),
  sourceRev: timestamp('source_rev', { withTimezone: true }),
  manualEdited: smallint('manual_edited').notNull().default(0),
  needsReview: smallint('needs_review').notNull().default(0),
  isDeleted: smallint('is_deleted').notNull().default(0),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
  updateTime: timestamp('update_time', { withTimezone: true }).notNull().defaultNow(),
})

export const blogCategory = pgTable('blog_category', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  name: varchar('name', { length: 50 }).notNull(),
  description: varchar('description', { length: 255 }),
  isDeleted: smallint('is_deleted').notNull().default(0),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
  updateTime: timestamp('update_time', { withTimezone: true }).notNull().defaultNow(),
})

export const blogTag = pgTable('blog_tag', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  name: varchar('name', { length: 50 }).notNull(),
  isDeleted: smallint('is_deleted').notNull().default(0),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
  updateTime: timestamp('update_time', { withTimezone: true }).notNull().defaultNow(),
})

export const blogArticleCategory = pgTable('blog_article_category', {
  articleId: bigint('article_id', { mode: 'number' }).notNull(),
  categoryId: bigint('category_id', { mode: 'number' }).notNull(),
})

export const blogArticleTag = pgTable('blog_article_tag', {
  articleId: bigint('article_id', { mode: 'number' }).notNull(),
  tagId: bigint('tag_id', { mode: 'number' }).notNull(),
})

export const blogComment = pgTable('blog_comment', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  articleId: bigint('article_id', { mode: 'number' }).notNull(),
  userId: bigint('user_id', { mode: 'number' }),
  nickname: varchar('nickname', { length: 50 }).notNull(),
  email: varchar('email', { length: 100 }).notNull(),
  website: varchar('website', { length: 255 }),
  content: text('content').notNull(),
  parentId: bigint('parent_id', { mode: 'number' }),
  rootId: bigint('root_id', { mode: 'number' }),
  status: smallint('status').notNull().default(1),
  ipAddress: varchar('ip_address', { length: 50 }),
  isDeleted: smallint('is_deleted').notNull().default(0),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
})

// V5：评论点赞（visitor_key 为 u:<userId> 或 ip:<ip>，同一访客对同一条评论唯一）
export const blogCommentLike = pgTable('blog_comment_like', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  commentId: bigint('comment_id', { mode: 'number' }).notNull(),
  visitorKey: varchar('visitor_key', { length: 100 }).notNull(),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
})

export const blogLink = pgTable('blog_link', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  name: varchar('name', { length: 100 }).notNull(),
  url: varchar('url', { length: 255 }).notNull(),
  logo: varchar('logo', { length: 255 }),
  description: varchar('description', { length: 255 }),
  sort: integer('sort').notNull().default(0),
  status: smallint('status').notNull().default(1),
  isDeleted: smallint('is_deleted').notNull().default(0),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
  updateTime: timestamp('update_time', { withTimezone: true }).notNull().defaultNow(),
})

export const blogConfig = pgTable('blog_config', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  configKey: varchar('config_key', { length: 50 }).notNull(),
  configValue: text('config_value'),
  configName: varchar('config_name', { length: 100 }).notNull(),
  isPublic: smallint('is_public').notNull().default(1),
  isSecret: smallint('is_secret').notNull().default(0),
  isDeleted: smallint('is_deleted').notNull().default(0),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
  updateTime: timestamp('update_time', { withTimezone: true }).notNull().defaultNow(),
})

// ==================== AI 层 ====================

export const aiProvider = pgTable('ai_provider', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  name: varchar('name', { length: 64 }).notNull(),
  baseUrl: varchar('base_url', { length: 255 }).notNull(),
  apiKey: varchar('api_key', { length: 255 }).notNull().default(''),
  model: varchar('model', { length: 128 }).notNull().default(''),
  isActive: smallint('is_active').notNull().default(0),
  enabled: smallint('enabled').notNull().default(1),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
  updateTime: timestamp('update_time', { withTimezone: true }).notNull().defaultNow(),
})

export const aiPrompt = pgTable('ai_prompt', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  scene: varchar('scene', { length: 64 }).notNull(),
  version: integer('version').notNull().default(1),
  content: text('content').notNull(),
  isActive: smallint('is_active').notNull().default(0),
  remark: varchar('remark', { length: 255 }),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
})

// ==================== 拾光碎念 ====================

export const memoryNote = pgTable('memory_note', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  userId: bigint('user_id', { mode: 'number' }).notNull(),
  kind: smallint('kind').notNull().default(1),
  coverPhoto: varchar('cover_photo', { length: 500 }).notNull().default(''),
  coverThumb: varchar('cover_thumb', { length: 500 }).notNull().default(''),
  autoTitle: varchar('auto_title', { length: 128 }).notNull().default(''),
  finalDiary: text('final_diary'),
  status: smallint('status').notNull().default(1),
  privacy: smallint('privacy').notNull().default(1),
  sealedAt: timestamp('sealed_at', { withTimezone: true }),
  emotions: text('emotions')
    .array()
    .notNull()
    .default(sql`'{}'::text[]`),
  finishTime: timestamp('finish_time', { withTimezone: true }),
  publishedArticleId: bigint('published_article_id', { mode: 'number' }),
  isDeleted: smallint('is_deleted').notNull().default(0),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
  updateTime: timestamp('update_time', { withTimezone: true }).notNull().defaultNow(),
})

export const memoryMessage = pgTable('memory_message', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  memoryId: bigint('memory_id', { mode: 'number' }).notNull(),
  userId: bigint('user_id', { mode: 'number' }).notNull(),
  msgType: smallint('msg_type').notNull().default(1),
  content: text('content'),
  imgUrl: varchar('img_url', { length: 500 }).notNull().default(''),
  emotion: varchar('emotion', { length: 32 }),
  isDeleted: smallint('is_deleted').notNull().default(0),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
})

export const memoryPhoto = pgTable('memory_photo', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  memoryId: bigint('memory_id', { mode: 'number' }),
  userId: bigint('user_id', { mode: 'number' }).notNull(),
  url: varchar('url', { length: 500 }).notNull(),
  thumbUrl: varchar('thumb_url', { length: 500 }).notNull().default(''),
  width: integer('width'),
  height: integer('height'),
  takenAt: timestamp('taken_at', { withTimezone: true }),
  storage: smallint('storage').notNull().default(1),
  sort: integer('sort').notNull().default(0),
  isDeleted: smallint('is_deleted').notNull().default(0),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
})

export const memoryEmbedding = pgTable('memory_embedding', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  userId: bigint('user_id', { mode: 'number' }).notNull(),
  memoryId: bigint('memory_id', { mode: 'number' }).notNull(),
  vectorKey: varchar('vector_key', { length: 64 }).notNull().default(''),
  textSnippet: varchar('text_snippet', { length: 1024 }).notNull().default(''),
  privacy: smallint('privacy').notNull().default(1),
  emotion: varchar('emotion', { length: 32 }),
  embedding: vector('embedding', { dimensions: 1024 }),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
})

export const memoryInsight = pgTable('memory_insight', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  userId: bigint('user_id', { mode: 'number' }).notNull(),
  memoryId: bigint('memory_id', { mode: 'number' }).notNull(),
  content: varchar('content', { length: 500 }).notNull(),
  emotion: varchar('emotion', { length: 32 }),
  embedding: vector('embedding', { dimensions: 1024 }),
  source: smallint('source').notNull().default(1),
  isDeleted: smallint('is_deleted').notNull().default(0),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
})

export const memoryEmotion = pgTable('memory_emotion', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  userId: bigint('user_id', { mode: 'number' }).notNull(),
  emotion: varchar('emotion', { length: 32 }).notNull(),
  aliases: text('aliases')
    .array()
    .notNull()
    .default(sql`'{}'::text[]`),
  lastSeenAt: timestamp('last_seen_at', { withTimezone: true }).notNull().defaultNow(),
})

export const memoryUserStat = pgTable('memory_user_stat', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  userId: bigint('user_id', { mode: 'number' }).notNull(),
  continueDays: integer('continue_days').notNull().default(1),
  totalMemory: integer('total_memory').notNull().default(0),
  lastRecordTime: timestamp('last_record_time', { withTimezone: true }),
})

export const memoryAccessLog = pgTable('memory_access_log', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  userId: bigint('user_id', { mode: 'number' }).notNull(),
  memoryId: bigint('memory_id', { mode: 'number' }),
  privacy: smallint('privacy').notNull(),
  action: varchar('action', { length: 32 }).notNull(),
  ipAddress: varchar('ip_address', { length: 50 }),
  userAgent: varchar('user_agent', { length: 255 }),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
})

// ==================== 念生 ====================

export const ideaState = pgTable('idea_state', {
  code: varchar('code', { length: 32 }).primaryKey(),
  name: varchar('name', { length: 32 }).notNull(),
  sort: integer('sort').notNull().default(0),
  isTerminal: smallint('is_terminal').notNull().default(0),
  color: varchar('color', { length: 16 }).notNull().default(''),
})

export const ideaTransitionRule = pgTable(
  'idea_transition_rule',
  {
    fromState: varchar('from_state', { length: 32 }).notNull(),
    toState: varchar('to_state', { length: 32 }).notNull(),
  },
  (table) => [primaryKey({ columns: [table.fromState, table.toState] })],
)

export const idea = pgTable('idea', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  userId: bigint('user_id', { mode: 'number' }).notNull(),
  content: text('content').notNull(),
  state: varchar('state', { length: 32 }).notNull().default('seed'),
  priority: smallint('priority').notNull().default(0),
  tags: text('tags')
    .array()
    .notNull()
    .default(sql`'{}'::text[]`),
  embedding: vector('embedding', { dimensions: 1024 }),
  source: smallint('source').notNull().default(1),
  sourceInsightId: bigint('source_insight_id', { mode: 'number' }),
  isDeleted: smallint('is_deleted').notNull().default(0),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
  updateTime: timestamp('update_time', { withTimezone: true }).notNull().defaultNow(),
})

export const ideaTransition = pgTable('idea_transition', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  ideaId: bigint('idea_id', { mode: 'number' }).notNull(),
  userId: bigint('user_id', { mode: 'number' }).notNull(),
  fromState: varchar('from_state', { length: 32 }),
  toState: varchar('to_state', { length: 32 }).notNull(),
  trigger: varchar('trigger', { length: 32 }).notNull().default('manual'),
  reason: text('reason'),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
})

export const ideaAnalysis = pgTable('idea_analysis', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  ideaId: bigint('idea_id', { mode: 'number' }).notNull(),
  userId: bigint('user_id', { mode: 'number' }).notNull(),
  kind: varchar('kind', { length: 16 }).notNull(),
  model: varchar('model', { length: 64 }).notNull().default(''),
  promptScene: varchar('prompt_scene', { length: 64 }),
  resultJson: jsonb('result_json').notNull(),
  degraded: smallint('degraded').notNull().default(0),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
})

export const ideaRelation = pgTable('idea_relation', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  userId: bigint('user_id', { mode: 'number' }).notNull(),
  fromIdeaId: bigint('from_idea_id', { mode: 'number' }).notNull(),
  toIdeaId: bigint('to_idea_id', { mode: 'number' }).notNull(),
  relType: varchar('rel_type', { length: 32 }).notNull().default('related'),
  weight: real('weight').notNull().default(1.0),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
})

// ==================== 工作台 ====================

export const workbenchProject = pgTable('workbench_project', {
  id: bigint('id', { mode: 'number' }).primaryKey().generatedAlwaysAsIdentity(),
  repo: varchar('repo', { length: 200 }).notNull(),
  name: varchar('name', { length: 100 }).notNull(),
  description: text('description'),
  category: varchar('category', { length: 50 }),
  tags: text('tags')
    .array()
    .notNull()
    .default(sql`'{}'::text[]`),
  branch: varchar('branch', { length: 100 }).notNull().default('main'),
  includeSource: smallint('include_source').notNull().default(1),
  assetMode: varchar('asset_mode', { length: 16 }).notNull().default('all'),
  assets: jsonb('assets')
    .$type<WorkbenchAsset[]>()
    .notNull()
    .default(sql`'[]'::jsonb`),
  featured: smallint('featured').notNull().default(0),
  sort: integer('sort').notNull().default(0),
  status: smallint('status').notNull().default(1),
  downloadCount: integer('download_count').notNull().default(0),
  releaseTag: varchar('release_tag', { length: 100 }),
  releaseName: varchar('release_name', { length: 200 }),
  releasePublishedAt: timestamp('release_published_at', { withTimezone: true }),
  releaseUrl: varchar('release_url', { length: 500 }),
  repoMeta: jsonb('repo_meta')
    .$type<WorkbenchRepoMeta>()
    .notNull()
    .default(sql`'{}'::jsonb`),
  syncedAt: timestamp('synced_at', { withTimezone: true }),
  syncAttemptAt: timestamp('sync_attempt_at', { withTimezone: true }),
  syncError: varchar('sync_error', { length: 500 }),
  isDeleted: smallint('is_deleted').notNull().default(0),
  createTime: timestamp('create_time', { withTimezone: true }).notNull().defaultNow(),
  updateTime: timestamp('update_time', { withTimezone: true }).notNull().defaultNow(),
})

export type SysUserRow = typeof sysUser.$inferSelect
export type ArticleRow = typeof blogArticle.$inferSelect
export type CategoryRow = typeof blogCategory.$inferSelect
export type TagRow = typeof blogTag.$inferSelect
export type CommentRow = typeof blogComment.$inferSelect
export type LinkRow = typeof blogLink.$inferSelect
export type ConfigRow = typeof blogConfig.$inferSelect
export type WorkbenchProjectRow = typeof workbenchProject.$inferSelect

export type AiProviderRow = typeof aiProvider.$inferSelect
export type AiPromptRow = typeof aiPrompt.$inferSelect
export type MemoryNoteRow = typeof memoryNote.$inferSelect
export type MemoryMessageRow = typeof memoryMessage.$inferSelect
export type MemoryPhotoRow = typeof memoryPhoto.$inferSelect
export type MemoryEmbeddingRow = typeof memoryEmbedding.$inferSelect
export type MemoryInsightRow = typeof memoryInsight.$inferSelect
export type MemoryEmotionRow = typeof memoryEmotion.$inferSelect
export type MemoryUserStatRow = typeof memoryUserStat.$inferSelect
export type MemoryAccessLogRow = typeof memoryAccessLog.$inferSelect
export type IdeaRow = typeof idea.$inferSelect
export type IdeaStateRow = typeof ideaState.$inferSelect
export type IdeaTransitionRow = typeof ideaTransition.$inferSelect
export type IdeaAnalysisRow = typeof ideaAnalysis.$inferSelect
export type IdeaRelationRow = typeof ideaRelation.$inferSelect
