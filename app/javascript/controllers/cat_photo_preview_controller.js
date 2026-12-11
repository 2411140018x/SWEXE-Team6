import { Controller } from "@hotwired/stimulus"

// 報告フォームで猫を選ぶと、その猫の写真を横に出す（Issue #43）
//   「わからない」          → 何も出さない
//   写真がある猫            → 写真（alt は「〇〇（地区）の写真」）
//   写真が無い猫            → 「写真なし」
// 写真のURLは、各 <option> の data-photo-url に入っている
export default class extends Controller {
  static targets = ["select", "image", "empty"]

  // 入力エラーで画面が出し直されたときも、選んでいた猫の写真が出るよう、最初に1回そろえる
  connect() {
    this.update()
  }

  update() {
    const option = this.selectTarget.selectedOptions[0]
    const photoUrl = option?.dataset.photoUrl

    if (!option || option.value === "") {
      this.imageTarget.hidden = true
      this.emptyTarget.hidden = true
    } else if (photoUrl) {
      this.imageTarget.src = photoUrl
      this.imageTarget.alt = `${option.textContent}の写真`
      this.imageTarget.hidden = false
      this.emptyTarget.hidden = true
    } else {
      this.imageTarget.hidden = true
      this.imageTarget.removeAttribute("src")
      this.emptyTarget.hidden = false
    }
  }
}
