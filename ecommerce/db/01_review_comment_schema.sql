-- ST0525 CA1: Review & Comment feature
-- Step 1: new tables + create_review function

CREATE TABLE IF NOT EXISTS review (
    id          SERIAL PRIMARY KEY,
    member_id   INTEGER NOT NULL REFERENCES member(id),
    product_id  INTEGER NOT NULL REFERENCES product(id),
    rating      INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5),
    review_text TEXT NOT NULL CHECK (length(trim(review_text)) > 0),
    created_at  TIMESTAMP NOT NULL DEFAULT NOW(),
    updated_at  TIMESTAMP,
    CONSTRAINT uq_review_member_product UNIQUE (member_id, product_id)
);

CREATE TABLE IF NOT EXISTS comment (
    id                SERIAL PRIMARY KEY,
    review_id         INTEGER NOT NULL REFERENCES review(id) ON DELETE CASCADE,
    member_id         INTEGER NOT NULL REFERENCES member(id),
    parent_comment_id INTEGER REFERENCES comment(id) ON DELETE CASCADE,
    comment_text      TEXT NOT NULL CHECK (length(trim(comment_text)) > 0),
    created_at        TIMESTAMP NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_review_product ON review(product_id);
CREATE INDEX IF NOT EXISTS idx_comment_review ON comment(review_id);

CREATE OR REPLACE FUNCTION create_review(
    p_member_id   INTEGER,
    p_product_id  INTEGER,
    p_rating      INTEGER,
    p_review_text TEXT
) RETURNS INTEGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_review_id INTEGER;
BEGIN
    IF p_rating IS NULL OR p_rating < 1 OR p_rating > 5 THEN
        RAISE EXCEPTION 'Rating must be between 1 and 5.';
    END IF;

    IF p_review_text IS NULL OR length(trim(p_review_text)) = 0 THEN
        RAISE EXCEPTION 'Review text cannot be empty.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM member WHERE id = p_member_id) THEN
        RAISE EXCEPTION 'Member does not exist.';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM product WHERE id = p_product_id) THEN
        RAISE EXCEPTION 'Product does not exist.';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM sale_order so
        JOIN sale_order_item soi ON soi.sale_order_id = so.id
        WHERE so.member_id = p_member_id
          AND soi.product_id = p_product_id
          AND so.status = 'COMPLETED'
    ) THEN
        RAISE EXCEPTION 'You can only review products from your completed orders.';
    END IF;

    IF EXISTS (
        SELECT 1 FROM review
        WHERE member_id = p_member_id AND product_id = p_product_id
    ) THEN
        RAISE EXCEPTION 'You have already reviewed this product.';
    END IF;

    INSERT INTO review (member_id, product_id, rating, review_text)
    VALUES (p_member_id, p_product_id, p_rating, trim(p_review_text))
    RETURNING id INTO v_review_id;

    RETURN v_review_id;
END;
$$;