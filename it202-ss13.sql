-- xóa database nếu đã tồn tại để làm mới

create database social_media;
use social_media;

-- =============================================
-- 1. tạo các bảng cơ bản (bài 1 & 2)
-- =============================================

create table users (
    user_id int primary key auto_increment,
    username varchar(50) unique not null,
    email varchar(100) unique not null,
    created_at date,
    follower_count int default 0,
    post_count int default 0
);

create table posts (
    post_id int primary key auto_increment,
    user_id int,
    content text,
    created_at datetime,
    like_count int default 0,
    foreign key (user_id) references users(user_id) on delete cascade
);

create table likes (
    like_id int primary key auto_increment,
    user_id int,
    post_id int,
    liked_at datetime default current_timestamp,
    foreign key (user_id) references users(user_id) on delete cascade,
    foreign key (post_id) references posts(post_id) on delete cascade
);

-- =============================================
-- 2. bảng bổ trợ (bài 4 & 6)
-- =============================================

create table post_history (
    history_id int primary key auto_increment,
    post_id int,
    old_content text,
    new_content text,
    changed_at datetime,
    changed_by_user_id int,
    foreign key (post_id) references posts(post_id) on delete cascade
);

create table friendships (
    follower_id int,
    followee_id int,
    status enum('pending', 'accepted') default 'accepted',
    primary key (follower_id, followee_id),
    foreign key (follower_id) references users(user_id) on delete cascade,
    foreign key (followee_id) references users(user_id) on delete cascade
);

-- =============================================
-- 3. triggers xử lý logic
-- =============================================

delimiter //

-- trigger bài 1: quản lý post_count
create trigger after_post_insert
after insert on posts
for each row
begin
    update users set post_count = post_count + 1 where user_id = new.user_id;
end //

create trigger after_post_delete
after delete on posts
for each row
begin
    update users set post_count = post_count - 1 where user_id = old.user_id;
end //

-- trigger bài 2 & 3: quản lý like_count và chặn tự like
create trigger before_like_insert
before insert on likes
for each row
begin
    declare owner_id int;
    select user_id into owner_id from posts where post_id = new.post_id;
    if new.user_id = owner_id then
        signal sqlstate '45000' set message_text = 'không thể tự thích bài viết của chính mình';
    end if;
end //

create trigger after_like_insert
after insert on likes
for each row
begin
    update posts set like_count = like_count + 1 where post_id = new.post_id;
end //

create trigger after_like_delete
after delete on likes
for each row
begin
    update posts set like_count = like_count - 1 where post_id = old.post_id;
end //

-- trigger bài 4: lưu lịch sử chỉnh sửa
create trigger before_post_update
before update on posts
for each row
begin
    if old.content <> new.content then
        insert into post_history (post_id, old_content, new_content, changed_at, changed_by_user_id)
        values (old.post_id, old.content, new.content, now(), old.user_id);
    end if;
end //

-- trigger bài 5: kiểm tra email và username
create trigger before_user_insert
before insert on users
for each row
begin
    if new.email not like '%@%.%' then
        signal sqlstate '45000' set message_text = 'định dạng email không hợp lệ';
    end if;
    if new.username regexp '[^a-z0-9_]' then
        signal sqlstate '45000' set message_text = 'username chỉ được chứa chữ, số và gạch dưới';
    end if;
end //

-- trigger bài 6: cập nhật follower_count
create trigger after_friendship_insert
after insert on friendships
for each row
begin
    update users set follower_count = follower_count + 1 where user_id = new.followee_id;
end //

create trigger after_friendship_delete
after delete on friendships
for each row
begin
    update users set follower_count = follower_count - 1 where user_id = old.followee_id;
end //

delimiter ;

-- =============================================
-- 4. views thống kê
-- =============================================

-- view bài 2
create view user_statistics as
select 
    u.user_id, 
    u.username, 
    u.post_count, 
    sum(ifnull(p.like_count, 0)) as total_likes
from users u
left join posts p on u.user_id = p.user_id
group by u.user_id, u.username, u.post_count;

-- view bài 6
create view user_profile as
select 
    u.username, 
    u.follower_count, 
    u.post_count, 
    (select sum(like_count) from posts where user_id = u.user_id) as total_likes
from users u;

-- =============================================
-- 5. procedures
-- =============================================

delimiter //

-- procedure bài 5
create procedure add_user(in p_user varchar(50), in p_email varchar(100), in p_date date)
begin
    insert into users (username, email, created_at) values (p_user, p_email, p_date);
end //

-- procedure bài 6
create procedure follow_user(in p_follower int, in p_followee int)
begin
    if p_follower = p_followee then
        signal sqlstate '45000' set message_text = 'không thể tự theo dõi chính mình';
    else
        insert ignore into friendships (follower_id, followee_id) values (p_follower, p_followee);
    end if;
end //

delimiter ;

-- =============================================
-- 6. kiểm thử dữ liệu
-- =============================================

-- thêm user mẫu
insert into users (username, email, created_at) values
('alice', 'alice@example.com', '2025-01-01'),
('bob', 'bob@example.com', '2025-01-02'),
('charlie', 'charlie@example.com', '2025-01-03');

-- thêm bài đăng
insert into posts (user_id, content, created_at) values
(1, 'hello world from alice!', '2025-01-10 10:00:00'),
(1, 'second post by alice', '2025-01-10 12:00:00'),
(2, 'bob first post', '2025-01-11 09:00:00'),
(3, 'charlie sharing thoughts', '2025-01-12 15:00:00');

-- thêm like
insert into likes (user_id, post_id, liked_at) values
(2, 1, '2025-01-10 11:00:00'),
(3, 1, '2025-01-10 13:00:00'),
(1, 3, '2025-01-11 10:00:00'),
(3, 4, '2025-01-12 16:00:00');

-- kiểm tra view và dữ liệu
select * from user_statistics;
select * from user_profile;