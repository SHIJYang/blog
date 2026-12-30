import UiButton from './Button.vue'
import UiInput from './Input.vue'
import UiInputNumber from './InputNumber.vue'
import UiSelect from './Select.vue'
import UiOption from './Option.vue'
import UiDialog from './Dialog.vue'
import UiDrawer from './Drawer.vue'
import UiForm from './Form.vue'
import UiFormItem from './FormItem.vue'
import UiTable from './Table.vue'
import UiTableColumn from './TableColumn.vue'
import UiPagination from './Pagination.vue'
import UiSwitch from './Switch.vue'
import UiRadioGroup from './RadioGroup.vue'
import UiRadio from './Radio.vue'
import UiCheckboxGroup from './CheckboxGroup.vue'
import UiCheckbox from './Checkbox.vue'
import UiTabs from './Tabs.vue'
import UiTabPane from './TabPane.vue'
import UiTag from './Tag.vue'
import {
  UiIcon,
  UiDivider,
  UiScrollbar,
  UiContainer,
  UiAside,
  UiHeader,
  UiMain,
  UiRow,
  UiCol,
  UiTooltip,
  UiLink,
  UiImage,
  UiEmpty,
  UiAlert,
  UiSkeleton,
  UiAvatar,
  UiCard
} from './simple.js'
import {
  UiCollapse,
  UiCollapseItem,
  UiTimeline,
  UiTimelineItem,
  UiUpload,
  UiDropdown,
  UiDropdownMenu,
  UiDropdownItem,
  UiMenu,
  UiMenuItem
} from './simple2.js'
import { loadingDirective } from './loading.js'

export { UiMessage, UiMessageBox } from './feedback.js'

export function installUi(app) {
  const components = {
    UiButton,
    UiInput,
    UiInputNumber,
    UiSelect,
    UiOption,
    UiDialog,
    UiDrawer,
    UiForm,
    UiFormItem,
    UiTable,
    UiTableColumn,
    UiPagination,
    UiSwitch,
    UiRadioGroup,
    UiRadio,
    UiCheckboxGroup,
    UiCheckbox,
    UiTabs,
    UiTabPane,
    UiTag,
    UiIcon,
    UiDivider,
    UiScrollbar,
    UiContainer,
    UiAside,
    UiHeader,
    UiMain,
    UiRow,
    UiCol,
    UiTooltip,
    UiLink,
    UiImage,
    UiEmpty,
    UiAlert,
    UiSkeleton,
    UiAvatar,
    UiCard,
    UiCollapse,
    UiCollapseItem,
    UiTimeline,
    UiTimelineItem,
    UiUpload,
    UiDropdown,
    UiDropdownMenu,
    UiDropdownItem,
    UiMenu,
    UiMenuItem
  }
  for (const [name, component] of Object.entries(components)) {
    app.component(name, component)
  }
  app.directive('loading', loadingDirective)
}
