import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts

/// Can it be merged, and if not, what is missing.
struct MergeCard: View {
    @Environment(Session.self) private var session
    var review: Review
    var whole: Review.Whole
    var merge: () -> Void
    @State private var busy = false

    private var mr: MergeRequest { whole.mr }
    private var status: String { mr.detailedMergeStatus ?? "" }
    private var running: Bool { (mr.headPipeline ?? whole.pipelines.first).map { Status($0.status).going } ?? false }
    private var ready: Bool { status == "mergeable" || status == "ci_still_running" }

    private var canMergeNow: Bool { ready || running && status == "ci_must_pass" }
    private var canRebase: Bool { status == "need_rebase" || (mr.divergedCommitsCount ?? 0) > 0 && !ready && mr.hasConflicts != true }
    private var hasButtons: Bool {
        session.canWrite && (mr.user?.canMerge != false || status == "need_rebase") && (mr.mergeWhenPipelineSucceeds == true || canMergeNow || status == "draft_status" || canRebase)
    }

    var body: some View {
        Card {
            HStack(spacing: 11) {
                IconView(look.0, size: 25).foregroundStyle(look.1)
                VStack(alignment: .leading, spacing: 2) {
                    Text(headline).font(Onest.headline).foregroundStyle(Theme.text)
                    if let more { Text(more).font(Onest.footnote).foregroundStyle(Theme.text2) }
                }
            }
            .accessibilityElement(children: .combine)

            VStack(spacing: 11) {
                if let p = mr.headPipeline ?? whole.pipelines.first {
                    NavigationLink(value: Place.pipeline(ProjectID(path: review.path), p.id)) {
                        row(StatusMark(Status(p.status), size: 20), T.mrPipeline, Status(p.status).word, arrow: true)
                    }
                    .buttonStyle(.plain)
                }
                if let a = whole.approvals, (a.approvalsRequired ?? 0) > 0 || a.approvedBy?.isEmpty == false {
                    let left = a.approvalsLeft ?? 0
                    HStack(spacing: 10) {
                        IconView(left == 0 ? .circleCheckFilled : .circleDashed, size: 20).foregroundStyle(left == 0 ? Theme.ok : Theme.text3)
                        Text(left == 0 ? T.mrApproved : T.mrApprovalsLeft(count: left)).font(Onest.subheadline)
                        Spacer(minLength: 0)
                        Faces((a.approvedBy ?? []).map(\.user))
                    }
                    .accessibilityElement(children: .combine)
                }
                if review.talk.open > 0 { row(IconView(.messageCircle, size: 20).foregroundStyle(Theme.warn), T.mrOpenThreads(count: review.talk.open), nil) }
                if let n = mr.divergedCommitsCount, n > 0 { row(IconView(.gitFork, size: 20).foregroundStyle(Theme.text3), T.mrBehind(count: n, branch: mr.targetBranch), nil) }
            }

            if let error = mr.mergeError, !error.isEmpty { Text(error).font(Onest.footnote).foregroundStyle(Theme.bad) }

            if hasButtons {
                HStack(spacing: 10) {
                    if mr.mergeWhenPipelineSucceeds == true {
                        Button { go { await review.cancelAutoMerge() } } label: { wide(T.mrCancelAuto, .playerStop) }.glassButton(.large)
                    } else if canMergeNow {
                        Button(action: merge) { wide(running ? T.mrMergeLater : T.mrMerge, running ? .clock : .gitMerge) }.mainButton()
                    } else if status == "draft_status" {
                        Button { go { await review.setDraft(false) } } label: { wide(T.mrReady, .gitPullRequest) }.glassButton(.large)
                    }
                    if canRebase {
                        Button { go { await review.rebase() } } label: { wide(T.mrRebase, .refresh) }.glassButton(.large)
                    }
                }
                .disabled(busy)
            }
        }
    }

    private func go(_ work: @escaping () async -> Void) { busy = true; Task { await work(); busy = false } }
    private func wide(_ title: String, _ icon: Icon) -> some View { Label(title, icon, size: 19).frame(maxWidth: .infinity).lineLimit(1).minimumScaleFactor(0.8) }

    private func row(_ mark: some View, _ title: String, _ value: String?, arrow: Bool = false) -> some View {
        HStack(spacing: 10) {
            mark
            Text(title).font(Onest.subheadline).foregroundStyle(Theme.text)
            Spacer(minLength: 0)
            if let value { Text(value).font(Onest.subheadline).foregroundStyle(Theme.text2) }
            if arrow { IconView(.chevronRight, size: 15).foregroundStyle(Theme.text3) }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var look: (Icon, Color) {
        if mr.mergeWhenPipelineSucceeds == true { return (.clock, Theme.run) }
        switch status {
        case "mergeable": return (.circleCheckFilled, Theme.ok)
        case "ci_still_running", "checking", "unchecked", "preparing", "approvals_syncing": return (.progress, Theme.run)
        case "conflict", "need_rebase", "ci_must_pass", "requested_changes", "broken_status": return (.alertTriangle, Theme.warn)
        default: return (.circleDashed, Theme.text3)
        }
    }

    private var headline: String {
        if mr.rebaseInProgress == true { return T.mrRebasing }
        if mr.mergeWhenPipelineSucceeds == true { return T.mrWillMerge }
        switch status {
        case "mergeable": return T.mrCanMerge
        case "checking", "unchecked", "preparing", "approvals_syncing": return T.mrChecking
        case "ci_still_running": return T.mrWaitPipeline
        case "ci_must_pass": return running ? T.mrWaitPipeline : T.mrNeedPipeline
        case "conflict": return T.mrHasConflicts
        case "need_rebase": return T.mrNeedRebase
        case "not_approved": return T.mrNeedApproval
        case "discussions_not_resolved": return T.mrNeedThreads
        case "draft_status": return T.mrIsDraft
        case "requested_changes": return T.mrChangesRequested
        default: return T.mrCannotMerge
        }
    }

    private var more: String? {
        switch status {
        case "conflict": T.mrHasConflictsText(branch: mr.targetBranch)
        case "mergeable" where mr.user?.canMerge == false: T.mrNoRight
        case "need_rebase": T.mrNeedRebaseText(branch: mr.targetBranch)
        case "blocked_status", "merge_request_blocked": T.mrBlocked
        case "security_policy_violations", "security_policy_evaluation": T.mrPolicy
        case "status_checks_must_pass": T.mrStatusChecks
        case "locked_paths", "locked_lfs_files": T.mrLocked
        default: nil
        }
    }
}

struct MergeSheet: View {
    @Environment(\.dismiss) private var dismiss
    var review: Review
    @State private var squash = false
    @State private var remove = true
    @State private var busy = false

    private var later: Bool { (review.mr?.headPipeline ?? review.whole.value?.pipelines.first).map { Status($0.status).going } ?? false }

    var body: some View {
        NavigationStack {
            GlassList {
                Part(footer: later ? T.mrMergeLaterText : nil) {
                    if let mr = review.mr {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(mr.title).font(Onest.headline)
                            Meta("\(mr.sourceBranch) → \(mr.targetBranch)", .gitMerge)
                        }
                        .padding(.vertical, 4)
                    }
                }
                Part {
                    Toggle(T.mrSquash, isOn: $squash)
                    Toggle(T.mrRemoveBranch, isOn: $remove)
                }
                .tint(Theme.accent)
            }
            .screen(T.mrMerge)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
            .safeAreaBar(edge: .bottom) {
                Button {
                    busy = true
                    Task { if await review.merge(squash: squash, removeBranch: remove, later: later) { dismiss() }; busy = false }
                } label: {
                    if busy { ProgressView().frame(maxWidth: .infinity) } else { Label(later ? T.mrMergeLater : T.mrMerge, later ? .clock : .gitMerge, size: 20).frame(maxWidth: .infinity) }
                }
                .mainButton().disabled(busy).padding(.horizontal, 20).padding(.bottom, 8)
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear {
            squash = review.mr?.squash ?? false
            remove = review.mr?.shouldRemoveSourceBranch ?? review.mr?.forceRemoveSourceBranch ?? true
        }
    }
}

/// The end of a review: a last word, an approval, everything sent at once.
struct FinishSheet: View {
    @Environment(\.dismiss) private var dismiss
    var review: Review
    @State private var words = ""
    @State private var approve = false
    @State private var busy = false

    var body: some View {
        NavigationStack {
            GlassList {
                if !review.drafts.isEmpty {
                    Part(T.mrDrafts(count: review.drafts.count)) {
                        ForEach(review.drafts) { d in
                            VStack(alignment: .leading, spacing: 4) {
                                if let p = d.position, let path = p.newPath { Text("\(path.split(separator: "/").last ?? ""):\(p.newLine ?? p.oldLine ?? 0)").font(Mono.caption).foregroundStyle(Theme.text2) }
                                Text(d.note).font(Onest.subheadline).lineLimit(3)
                            }
                            .swipeActions { Button(role: .destructive) { Task { await review.drop(d) } } label: { Image(icon: .trash) }.accessibilityLabel(T.commonDelete) }
                        }
                    }
                }
                Part { TextField(T.mrLastWord, text: $words, axis: .vertical).lineLimit(3...8) }
                if review.approvals?.userCanApprove == true { Part { Toggle(T.mrAndApprove, isOn: $approve).tint(Theme.accent) } }
            }
            .screen(T.mrFinish)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) {
                    ConfirmButton(T.talkSend, busy: busy) { busy = true; Task { if await review.send(words, approve: approve) { dismiss() }; busy = false } }
                        .disabled(review.drafts.isEmpty && words.allSatisfy(\.isWhitespace) && !approve)
                }
            }
        }
    }
}
