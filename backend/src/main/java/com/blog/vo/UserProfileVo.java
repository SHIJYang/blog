package com.blog.vo;

import lombok.Data;

import java.time.LocalDateTime;

/**
 * 当前登录用户的资料视图。
 * <p>
 * 刻意与 {@code SysUser} 分开：实体里有 password / privacyPinHash / pinFailedCount 等
 * 敏感字段，返回前端时只保留白名单字段，避免哪天新增了敏感列被顺手带出去。
 */
@Data
public class UserProfileVo {
    private Long id;
    private String username;
    private String nickname;
    private String email;
    private String avatar;
    private String role;
    private Integer status;
    private LocalDateTime createTime;
    private LocalDateTime lastLoginTime;
}
