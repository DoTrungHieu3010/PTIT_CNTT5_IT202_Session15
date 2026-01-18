drop database if exists mini_social_network;
create database mini_social_network;
use mini_social_network;

create table users (
    user_id int auto_increment primary key,
    username varchar(50) not null unique,
    password varchar(255) not null,
    email varchar(100) not null unique,
    created_at datetime default current_timestamp
);

create table posts (
    post_id int auto_increment primary key,
    user_id int,
    content text not null,
    created_at datetime default current_timestamp,
    like_count int default 0,
    foreign key (user_id) references users(user_id) on delete cascade
);

create table comments (
    comment_id int auto_increment primary key,
    post_id int,
    user_id int,
    content text not null,
    created_at datetime default current_timestamp,
    foreign key (post_id) references posts(post_id) on delete cascade,
    foreign key (user_id) references users(user_id) on delete cascade
);

create table likes (
    user_id int,
    post_id int,
    created_at datetime default current_timestamp,
    primary key (user_id, post_id),
    foreign key (user_id) references users(user_id) on delete cascade,
    foreign key (post_id) references posts(post_id) on delete cascade
);

create table friends (
    user_id int,
    friend_id int,
    status varchar(20) default 'pending',
    created_at datetime default current_timestamp,
    primary key (user_id, friend_id),
    check (status in ('pending','accepted')),
    foreign key (user_id) references users(user_id) on delete cascade,
    foreign key (friend_id) references users(user_id) on delete cascade
);

create table user_log (
    log_id int auto_increment primary key,
    user_id int,
    action varchar(100),
    log_time datetime default current_timestamp
);

create table post_log (
    log_id int auto_increment primary key,
    post_id int,
    action varchar(100),
    log_time datetime default current_timestamp
);

delimiter $$

create procedure sp_register_user(
    in p_username varchar(50),
    in p_password varchar(255),
    in p_email varchar(100)
)
begin
    if exists (select 1 from users where username = p_username) then
        signal sqlstate '45000' set message_text = 'username da ton tai';
    end if;

    if exists (select 1 from users where email = p_email) then
        signal sqlstate '45000' set message_text = 'email da ton tai';
    end if;

    insert into users(username,password,email)
    values(p_username,p_password,p_email);
end$$

delimiter ;

delimiter $$

create trigger tg_after_insert_users
after insert on users
for each row
begin
    insert into user_log(user_id,action)
    values(new.user_id,'register');
end$$

delimiter ;

delimiter $$

create procedure sp_create_post(
    in p_user_id int,
    in p_content text
)
begin
    if p_content is null or length(trim(p_content)) = 0 then
        signal sqlstate '45000' set message_text = 'noi dung rong';
    end if;

    insert into posts(user_id,content)
    values(p_user_id,p_content);
end$$

delimiter ;

delimiter $$

create trigger tg_after_insert_posts
after insert on posts
for each row
begin
    insert into post_log(post_id,action)
    values(new.post_id,'create_post');
end$$

delimiter ;

delimiter $$

create trigger tg_after_insert_likes
after insert on likes
for each row
begin
    update posts
    set like_count = like_count + 1
    where post_id = new.post_id;
end$$

delimiter ;

delimiter $$

create trigger tg_after_delete_likes
after delete on likes
for each row
begin
    update posts
    set like_count = like_count - 1
    where post_id = old.post_id;
end$$

delimiter ;

delimiter $$

create procedure sp_send_friend_request(
    in p_sender int,
    in p_receiver int
)
begin
    if p_sender = p_receiver then
        signal sqlstate '45000' set message_text = 'khong the tu ket ban';
    end if;

    if exists (
        select 1 from friends
        where user_id = p_sender and friend_id = p_receiver
    ) then
        signal sqlstate '45000' set message_text = 'da gui loi moi';
    end if;

    insert into friends(user_id,friend_id)
    values(p_sender,p_receiver);
end$$

delimiter ;

delimiter $$

create trigger tg_after_update_friends
after update on friends
for each row
begin
    if old.status = 'pending' and new.status = 'accepted' then
        if not exists (
            select 1 from friends
            where user_id = new.friend_id and friend_id = new.user_id
        ) then
            insert into friends(user_id,friend_id,status)
            values(new.friend_id,new.user_id,'accepted');
        end if;
    end if;
end$$

delimiter ;

delimiter $$

create procedure sp_remove_friend(
    in p_user1 int,
    in p_user2 int
)
begin
    start transaction;

    delete from friends
    where (user_id = p_user1 and friend_id = p_user2)
       or (user_id = p_user2 and friend_id = p_user1);

    commit;
end$$

delimiter ;

delimiter $$

create procedure sp_delete_post(
    in p_post_id int,
    in p_user_id int
)
begin
    declare owner_id int;

    select user_id into owner_id
    from posts
    where post_id = p_post_id;

    if owner_id <> p_user_id then
        signal sqlstate '45000' set message_text = 'khong co quyen xoa';
    end if;

    start transaction;

    delete from posts where post_id = p_post_id;

    commit;
end$$

delimiter ;

delimiter $$

create procedure sp_delete_user(
    in p_user_id int
)
begin
    start transaction;

    delete from users where user_id = p_user_id;

    commit;
end$$

delimiter ;

insert into users(username,password,email) values
('alice','pwd1','alice@mail.com'),
('bob','pwd2','bob@mail.com'),
('charlie','pwd3','charlie@mail.com'),
('david','pwd4','david@mail.com');

call sp_create_post(1,'post 1 by alice');
call sp_create_post(1,'post 2 by alice');
call sp_create_post(2,'post by bob');

insert into likes values (2,1,now());
insert into likes values (3,1,now());
insert into likes values (1,3,now());

call sp_send_friend_request(1,2);
update friends set status='accepted' where user_id=1 and friend_id=2;

call sp_remove_friend(1,2);

call sp_delete_post(1,1);

call sp_delete_user(4);

select * from users;
select * from posts;
select * from comments;
select * from likes;
select * from friends;
select * from user_log;
select * from post_log;
