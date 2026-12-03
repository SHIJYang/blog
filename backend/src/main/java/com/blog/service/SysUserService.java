package com.blog.service;

import com.baomidou.mybatisplus.extension.service.IService;
import com.blog.dto.LoginDto;
import com.blog.dto.PasswordChangeDto;
import com.blog.dto.ProfileSaveDto;
import com.blog.dto.RegisterDto;
import com.blog.entity.SysUser;
import com.blog.vo.UserProfileVo;

import java.util.Map;

public interface SysUserService extends IService<SysUser> {
    /**
     * 用户登录，成功后颁发 JWT 令牌
     *
     * @param clientIp 来源 IP，仅用于登录审计，可为 null
     */
    Map<String, String> login(LoginDto loginDto, String clientIp);

    /**
     * 用户自助注册
     */
    void register(RegisterDto registerDto);

    /**
     * 当前登录用户资料
     */
    UserProfileVo profile(Long userId);

    /**
     * 修改自己的昵称 / 邮箱 / 头像
     */
    UserProfileVo updateProfile(Long userId, ProfileSaveDto dto);

    /**
     * 自助修改密码（校验原密码 + 强度）
     */
    void changePassword(Long userId, PasswordChangeDto dto);

    /**
     * 管理员重置他人密码（不需要原密码，仍走强度校验）
     */
    void resetPassword(Long userId, String newPassword);

    /**
     * 密码强度校验（8-20 位、字母+数字），供注册/改密/管理员建号共用一套口径
     */
    void validatePassword(String password);
}
