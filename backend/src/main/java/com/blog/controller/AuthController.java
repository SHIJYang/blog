package com.blog.controller;

import com.blog.common.Result;
import com.blog.dto.LoginDto;
import com.blog.dto.PasswordChangeDto;
import com.blog.dto.ProfileSaveDto;
import com.blog.dto.RegisterDto;
import com.blog.security.user.LoginUser;
import com.blog.security.utils.JwtUtils;
import com.blog.security.utils.SecurityUtils;
import com.blog.service.SysUserService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.apache.commons.lang3.StringUtils;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.web.bind.annotation.*;

import java.util.HashMap;
import java.util.Map;

@RestController
@RequestMapping("/api/auth")
@RequiredArgsConstructor
public class AuthController {

    private final SysUserService sysUserService;
    private final JwtUtils jwtUtils;

    @PostMapping("/register")
    public Result<?> register(@Valid @RequestBody RegisterDto registerDto) {
        sysUserService.register(registerDto);
        return Result.success("注册成功");
    }

    @PostMapping("/login")
    public Result<?> login(@Valid @RequestBody LoginDto loginDto, HttpServletRequest request) {
        // 直接获取包含 token 和 role 的 Map 结果
        Map<String, String> loginResult = sysUserService.login(loginDto, clientIp(request));
        return Result.success(loginResult);
    }

    /**
     * 当前登录用户资料：前端登录后拉一次缓存到 store，用于顶部头像/昵称与个人中心回填
     */
    @GetMapping("/me")
    public Result<?> me() {
        return Result.success(sysUserService.profile(SecurityUtils.getUserId()));
    }

    /**
     * 修改自己的昵称 / 邮箱 / 头像（不含角色、状态，防提权）
     */
    @PutMapping("/profile")
    public Result<?> updateProfile(@Valid @RequestBody ProfileSaveDto dto) {
        return Result.success(sysUserService.updateProfile(SecurityUtils.getUserId(), dto), "资料已更新");
    }

    /**
     * 自助修改密码：必须带原密码
     */
    @PutMapping("/password")
    public Result<?> changePassword(@Valid @RequestBody PasswordChangeDto dto) {
        sysUserService.changePassword(SecurityUtils.getUserId(), dto);
        return Result.success("密码修改成功");
    }

    /**
     * 静默续期：用仍在有效期内的 token 换一张新的 7 天票
     */
    @PostMapping("/refresh")
    public Result<?> refresh() {
        LoginUser loginUser = SecurityUtils.getLoginUser();
        if (loginUser == null) {
            return Result.error(401, "登录已失效，请重新登录");
        }
        String role = "READER";
        if (loginUser.getAuthorities() != null) {
            for (GrantedAuthority authority : loginUser.getAuthorities()) {
                role = authority.getAuthority().replace("ROLE_", "");
                break;
            }
        }
        Map<String, String> result = new HashMap<>();
        result.put("token", jwtUtils.generateToken(loginUser.getUsername(), role));
        result.put("role", role);
        return Result.success(result, "续期成功");
    }

    /** 取真实来源 IP：Nginx 反代后直接拿 request.getRemoteAddr() 是 127.0.0.1 */
    private String clientIp(HttpServletRequest request) {
        String forwarded = request.getHeader("X-Forwarded-For");
        if (StringUtils.isNotBlank(forwarded)) {
            String first = forwarded.split(",")[0].trim();
            if (StringUtils.isNotBlank(first)) {
                return first;
            }
        }
        String real = request.getHeader("X-Real-IP");
        if (StringUtils.isNotBlank(real)) {
            return real.trim();
        }
        return request.getRemoteAddr();
    }
}
