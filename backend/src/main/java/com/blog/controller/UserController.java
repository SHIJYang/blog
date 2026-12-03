package com.blog.controller;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.blog.common.Result;
import com.blog.entity.SysUser;
import com.blog.security.utils.SecurityUtils;
import com.blog.service.SysUserService;
import lombok.RequiredArgsConstructor;
import org.apache.commons.lang3.StringUtils;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/admin/users")
@RequiredArgsConstructor
@PreAuthorize("hasRole('ADMIN')") // 仅限具有管理员（ADMIN）角色的用户可操作该接口
public class UserController {

    private final SysUserService sysUserService;
    private final PasswordEncoder passwordEncoder;

    /**
     * 条件分页查询用户列表
     */
    @GetMapping("/page")
    public Result<?> getPage(
            @RequestParam(defaultValue = "1") Integer current,
            @RequestParam(defaultValue = "10") Integer size,
            @RequestParam(required = false) String keyword) {

        Page<SysUser> page = new Page<>(current, size);
        LambdaQueryWrapper<SysUser> wrapper = new LambdaQueryWrapper<>();

        if (StringUtils.isNotBlank(keyword)) {
            wrapper.and(w -> w.like(SysUser::getUsername, keyword)
                    .or()
                    .like(SysUser::getNickname, keyword));
        }

        wrapper.orderByDesc(SysUser::getCreateTime);
        sysUserService.page(page, wrapper);

        // 安全考虑，返回前端时将密码与 PIN 哈希抹去
        page.getRecords().forEach(user -> {
            user.setPassword(null);
            user.setPrivacyPinHash(null);
        });
        return Result.success(page);
    }

    /**
     * 根据 ID 获取单个用户详情
     */
    @GetMapping("/{id}")
    public Result<?> getById(@PathVariable Long id) {
        SysUser user = sysUserService.getById(id);
        if (user != null) {
            user.setPassword(null);
            user.setPrivacyPinHash(null);
        }
        return Result.success(user);
    }

    /**
     * 管理员手动创建新用户
     */
    @PostMapping
    public Result<?> create(@RequestBody SysUser user) {
        if (StringUtils.isBlank(user.getPassword())) {
            return Result.error(400, "密码不能为空");
        }
        sysUserService.validatePassword(user.getPassword());
        user.setPassword(passwordEncoder.encode(user.getPassword()));
        if (StringUtils.isBlank(user.getRole())) {
            user.setRole("READER");
        }
        sysUserService.save(user);
        return Result.success("用户创建成功");
    }

    /**
     * 修改用户信息（管理员）
     * <p>
     * 三条红线：不能改自己的角色/状态（会把自己锁在后台外）、不能把最后一个可用管理员
     * 降级或禁用（后台将无人可进）、填了密码就走重置流程（此前这里被静默忽略）。
     */
    @PutMapping
    public Result<?> update(@RequestBody SysUser user) {
        if (user.getId() == null) {
            return Result.error(400, "用户 ID 不能为空");
        }

        SysUser target = sysUserService.getById(user.getId());
        if (target == null) {
            return Result.error(404, "用户不存在");
        }

        Long operatorId = SecurityUtils.getUserId();
        boolean isSelf = target.getId().equals(operatorId);

        if (isSelf && StringUtils.isNotBlank(user.getRole())
                && !user.getRole().equals(target.getRole())) {
            return Result.error(400, "不能修改自己的角色，请让其他管理员操作");
        }
        if (isSelf && user.getStatus() != null && user.getStatus() != 1) {
            return Result.error(400, "不能禁用自己的账号");
        }

        boolean demoting = StringUtils.isNotBlank(user.getRole())
                && "ADMIN".equals(target.getRole()) && !"ADMIN".equals(user.getRole());
        boolean disabling = user.getStatus() != null && user.getStatus() == 0
                && target.getStatus() != null && target.getStatus() == 1;
        if (demoting || disabling) {
            long activeAdmins = sysUserService.count(new LambdaQueryWrapper<SysUser>()
                    .eq(SysUser::getRole, "ADMIN")
                    .eq(SysUser::getStatus, 1));
            if (activeAdmins <= 1) {
                return Result.error(400, "这是系统最后一个管理员，不能删除、禁用或降级");
            }
        }

        // 填了密码 = 重置该用户密码；留空则不动（MyBatis-Plus 默认忽略 null 字段）
        if (StringUtils.isNotBlank(user.getPassword())) {
            sysUserService.resetPassword(user.getId(), user.getPassword());
        }
        user.setPassword(null);
        user.setUsername(null); // 用户名不允许随意更改
        sysUserService.updateById(user);
        return Result.success("用户信息更新成功");
    }

    /**
     * 删除用户 (触发 MyBatis Plus 逻辑删除)
     */
    @DeleteMapping("/{id}")
    public Result<?> delete(@PathVariable Long id) {
        if (id.equals(SecurityUtils.getUserId())) {
            return Result.error(400, "不能删除当前登录的账号");
        }
        SysUser target = sysUserService.getById(id);
        if (target == null) {
            return Result.error(404, "用户不存在");
        }
        if ("ADMIN".equals(target.getRole()) && target.getStatus() != null && target.getStatus() == 1) {
            long activeAdmins = sysUserService.count(new LambdaQueryWrapper<SysUser>()
                    .eq(SysUser::getRole, "ADMIN")
                    .eq(SysUser::getStatus, 1));
            if (activeAdmins <= 1) {
                return Result.error(400, "这是系统最后一个管理员，不能删除、禁用或降级");
            }
        }
        sysUserService.removeById(id);
        return Result.success("用户删除成功");
    }
}