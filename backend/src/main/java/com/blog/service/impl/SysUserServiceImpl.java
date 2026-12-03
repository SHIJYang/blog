package com.blog.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper;
import com.baomidou.mybatisplus.extension.service.impl.ServiceImpl;
import com.blog.common.BusinessException;
import com.blog.dto.LoginDto;
import com.blog.dto.PasswordChangeDto;
import com.blog.dto.ProfileSaveDto;
import com.blog.dto.RegisterDto;
import com.blog.entity.SysUser;
import com.blog.mapper.SysUserMapper;
import com.blog.security.utils.JwtUtils;
import com.blog.service.SysUserService;
import com.blog.vo.UserProfileVo;
import lombok.RequiredArgsConstructor;
import org.apache.commons.lang3.StringUtils;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.Authentication;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Duration;
import java.time.LocalDateTime;
import java.util.HashMap;
import java.util.Map;

@Service
@RequiredArgsConstructor
public class SysUserServiceImpl extends ServiceImpl<SysUserMapper, SysUser> implements SysUserService {

    /** 密码策略：与 next-web 的 services/user.ts 保持同一口径 */
    private static final int PASSWORD_MIN = 8;
    private static final int PASSWORD_MAX = 20;

    /** 连续失败多少次锁定、锁多久 */
    private static final int LOGIN_MAX_FAILURES = 5;
    private static final int LOGIN_LOCK_MINUTES = 15;

    private final AuthenticationManager authenticationManager;
    private final JwtUtils jwtUtils;
    private final PasswordEncoder passwordEncoder;

    @Override
    public Map<String, String> login(LoginDto loginDto, String clientIp) {
        SysUser existing = this.getOne(new LambdaQueryWrapper<SysUser>()
                .eq(SysUser::getUsername, loginDto.getUsername()));

        // 1. 锁定中直接拒绝，不再走认证（避免锁定期间还跑一次 BCrypt）
        if (existing != null && existing.getLoginLockedUntil() != null
                && existing.getLoginLockedUntil().isAfter(LocalDateTime.now())) {
            long remain = Math.max(1,
                    Duration.between(LocalDateTime.now(), existing.getLoginLockedUntil()).toMinutes() + 1);
            throw new BusinessException(401, "账号已锁定，请 " + remain + " 分钟后重试，或联系管理员重置密码");
        }

        // 2. 使用 Spring Security 的 AuthenticationManager 校验账密
        UsernamePasswordAuthenticationToken authenticationToken =
                new UsernamePasswordAuthenticationToken(loginDto.getUsername(), loginDto.getPassword());

        Authentication authenticate;
        try {
            authenticate = authenticationManager.authenticate(authenticationToken);
        } catch (Exception e) {
            // 密码错误：失败计数按账号维度累计（换 IP 也拦得住），用户名不存在则不落库
            if (existing != null) {
                recordLoginFailure(existing);
            }
            throw new BusinessException(401, "用户名或密码错误");
        }

        SysUser user = existing;
        if (user == null || authenticate == null) {
            throw new BusinessException(401, "用户名或密码错误");
        }

        // 3. 成功：清零失败计数、记录登录审计
        this.update(new LambdaUpdateWrapper<SysUser>()
                .eq(SysUser::getId, user.getId())
                .set(SysUser::getLoginFailedCount, 0)
                .set(SysUser::getLoginLockedUntil, null)
                .set(SysUser::getLastLoginTime, LocalDateTime.now())
                .set(SysUser::getLastLoginIp, StringUtils.left(clientIp, 64))
                .set(SysUser::getUpdateTime, LocalDateTime.now()));

        String token = jwtUtils.generateToken(user.getUsername(), user.getRole());

        Map<String, String> result = new HashMap<>();
        result.put("token", token);
        result.put("role", user.getRole());
        return result;
    }

    /**
     * 记一次登录失败，达到阈值写入锁定截止时间。
     * 与封存 PIN 的 pin_failed_count 完全分开，互不影响。
     */
    private void recordLoginFailure(SysUser user) {
        int next = (user.getLoginFailedCount() == null ? 0 : user.getLoginFailedCount()) + 1;
        boolean shouldLock = next >= LOGIN_MAX_FAILURES;

        this.update(new LambdaUpdateWrapper<SysUser>()
                .eq(SysUser::getId, user.getId())
                .set(SysUser::getLoginFailedCount, shouldLock ? 0 : next)
                .set(SysUser::getLoginLockedUntil,
                        shouldLock ? LocalDateTime.now().plusMinutes(LOGIN_LOCK_MINUTES) : null)
                .set(SysUser::getUpdateTime, LocalDateTime.now()));
    }

    @Override
    public void register(RegisterDto registerDto) {
        assertPasswordStrength(registerDto.getPassword());

        // 1. 校验用户名排他
        long countUsername = this.count(new LambdaQueryWrapper<SysUser>()
                .eq(SysUser::getUsername, registerDto.getUsername()));
        if (countUsername > 0) {
            throw new BusinessException(400, "该用户名已被注册");
        }

        // 2. 校验邮箱排他
        long countEmail = this.count(new LambdaQueryWrapper<SysUser>()
                .eq(SysUser::getEmail, registerDto.getEmail()));
        if (countEmail > 0) {
            throw new BusinessException(400, "该邮箱已被绑定");
        }

        // 3. 构建用户并存储
        SysUser user = new SysUser();
        user.setUsername(registerDto.getUsername());
        user.setPassword(passwordEncoder.encode(registerDto.getPassword())); // 密码强哈希
        user.setNickname(registerDto.getNickname());
        user.setEmail(registerDto.getEmail());
        user.setRole("READER"); // 读者自主注册默认为 READER
        user.setStatus(1);      // 默认启用

        this.save(user);
    }

    @Override
    public UserProfileVo profile(Long userId) {
        return toVo(requireUser(userId));
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public UserProfileVo updateProfile(Long userId, ProfileSaveDto dto) {
        requireUser(userId);

        // 用 UpdateWrapper 而不是 updateById：实体方式会忽略 null 字段，
        // 导致"清空头像"这类需求永远写不进去
        LambdaUpdateWrapper<SysUser> update = new LambdaUpdateWrapper<SysUser>()
                .eq(SysUser::getId, userId);
        boolean touched = false;

        if (StringUtils.isNotBlank(dto.getNickname())) {
            update.set(SysUser::getNickname, dto.getNickname().trim());
            touched = true;
        }

        if (StringUtils.isNotBlank(dto.getEmail())) {
            String email = dto.getEmail().trim();
            long conflict = this.count(new LambdaQueryWrapper<SysUser>()
                    .eq(SysUser::getEmail, email)
                    .ne(SysUser::getId, userId));
            if (conflict > 0) {
                throw new BusinessException(400, "该邮箱已被其他账号绑定");
            }
            update.set(SysUser::getEmail, email);
            touched = true;
        }

        // 头像允许清空：显式传空串表示移除
        if (dto.getAvatar() != null) {
            String avatar = dto.getAvatar().trim();
            update.set(SysUser::getAvatar, StringUtils.isEmpty(avatar) ? null : avatar);
            touched = true;
        }

        if (touched) {
            update.set(SysUser::getUpdateTime, LocalDateTime.now());
            this.update(update);
        }

        return toVo(requireUser(userId));
    }

    @Override
    public void changePassword(Long userId, PasswordChangeDto dto) {
        SysUser user = requireUser(userId);

        if (!passwordEncoder.matches(dto.getOldPassword(), user.getPassword())) {
            throw new BusinessException(400, "原密码不正确");
        }
        if (dto.getOldPassword().equals(dto.getNewPassword())) {
            throw new BusinessException(400, "新密码不能与原密码相同");
        }
        assertPasswordStrength(dto.getNewPassword());

        this.update(new LambdaUpdateWrapper<SysUser>()
                .eq(SysUser::getId, userId)
                .set(SysUser::getPassword, passwordEncoder.encode(dto.getNewPassword()))
                .set(SysUser::getUpdateTime, LocalDateTime.now()));
    }

    @Override
    public void resetPassword(Long userId, String newPassword) {
        assertPasswordStrength(newPassword);
        requireUser(userId);

        // 重置密码顺便解锁，避免管理员改完还要干等锁定时间
        this.update(new LambdaUpdateWrapper<SysUser>()
                .eq(SysUser::getId, userId)
                .set(SysUser::getPassword, passwordEncoder.encode(newPassword))
                .set(SysUser::getLoginFailedCount, 0)
                .set(SysUser::getLoginLockedUntil, null)
                .set(SysUser::getUpdateTime, LocalDateTime.now()));
    }

    private SysUser requireUser(Long userId) {
        SysUser user = this.getById(userId);
        if (user == null) {
            throw new BusinessException(404, "用户不存在");
        }
        return user;
    }

    /** 8-20 位且同时包含字母和数字；历史短密码不追溯，只在设置新密码时生效 */
    @Override
    public void validatePassword(String password) {
        if (password == null || password.length() < PASSWORD_MIN || password.length() > PASSWORD_MAX) {
            throw new BusinessException(400,
                    "密码长度需在 " + PASSWORD_MIN + "-" + PASSWORD_MAX + " 位之间");
        }
        if (!password.matches(".*[A-Za-z].*") || !password.matches(".*\\d.*")) {
            throw new BusinessException(400, "密码需同时包含字母和数字");
        }
    }

    /** 内部沿用同一实现，避免两条口令规则 */
    private void assertPasswordStrength(String password) {
        validatePassword(password);
    }

    private UserProfileVo toVo(SysUser user) {
        UserProfileVo vo = new UserProfileVo();
        vo.setId(user.getId());
        vo.setUsername(user.getUsername());
        vo.setNickname(user.getNickname());
        vo.setEmail(user.getEmail());
        vo.setAvatar(user.getAvatar());
        vo.setRole(user.getRole());
        vo.setStatus(user.getStatus());
        vo.setCreateTime(user.getCreateTime());
        vo.setLastLoginTime(user.getLastLoginTime());
        return vo;
    }
}
