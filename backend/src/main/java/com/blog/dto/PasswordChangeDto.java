package com.blog.dto;

import jakarta.validation.constraints.NotBlank;
import lombok.Data;

/** 自助修改密码：必须校验原密码，防止 token 泄露后被直接改密 */
@Data
public class PasswordChangeDto {
    @NotBlank(message = "请输入原密码")
    private String oldPassword;

    @NotBlank(message = "请输入新密码")
    private String newPassword;
}
