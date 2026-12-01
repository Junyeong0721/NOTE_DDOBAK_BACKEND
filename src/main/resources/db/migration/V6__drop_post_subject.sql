-- 과목은 사람마다 다르게 적어(예: "11", "수학", "미적분") 칩이 너무 많아져서 없앤다 (12/1 사용자 결정)
DROP INDEX idx_post_subject ON community_post;
ALTER TABLE community_post DROP COLUMN subject;
