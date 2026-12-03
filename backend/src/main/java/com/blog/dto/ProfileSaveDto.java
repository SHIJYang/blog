package com.blog.dto;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.Size;
import lombok.Data;

/**
 * 自助修改资料：只开放昵称 / 邮箱 / 头像。
 * 用户名是登录凭据、角色状态属于管理员权限，都不在这里接收（防提权）。
 */
@Data
public class ProfileSaveDto {
    @Size(min = 1, max = 50, message = "昵称长度需在 1-50 位之间")
    private String nickname;

    @Email(message = "邮箱格式不正确")
    @Size(max = 100, message = "邮箱过长")
    private String email;

    /** 空串表示移除头像 */
    @Size(max = 255, message = "头像地址过长")
    private String avatar;
}
