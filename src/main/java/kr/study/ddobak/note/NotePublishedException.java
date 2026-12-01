package kr.study.ddobak.note;

/** 커뮤니티에 공개 중인 노트는 공개를 먼저 그만해야 지울 수 있다 (409) */
public class NotePublishedException extends RuntimeException {
    public NotePublishedException() {
        super("커뮤니티에 공개 중인 노트는 삭제할 수 없어요. 먼저 공개를 그만해 주세요.");
    }
}
