import Design
import GitLabAPI
import Kit
import SwiftUI
import Texts
import Vault

/// Can it be merged, and if not, what is missing.
struct MergePart: View {
    @Environment(Session.self) private var session
    @Environment(\.dynamicTypeSize) private var type
    var review: Review
    var whole: Review.Whole
    var merge: () -> Void
    @State private var busy = false
    @State private var leaving = false

    private var mr: MergeRequest { whole.mr }
    private var status: String { mr.detailedMergeStatus ?? "" }
    private var running: Bool { (mr.headPipeline ?? whole.pipelines.first).map { Status($0.status).going } ?? false }
    private var ready: Bool { status == "mergeable" || status == "ci_still_running" }

    private var canMergeNow: Bool { ready || running && status == "ci_must_pass" }
    private var canRebase: Bool { status == "need_rebase" || (mr.divergedCommitsCount ?? 0) > 0 && !ready && mr.hasConflicts != true }
    private var hasButtons: Bool {
        session.canWrite && (mr.user?.canMerge != false || status == "need_rebase") && (whole.car != nil || mr.mergeWhenPipelineSucceeds == true || canMergeNow || status == "draft_status" || canRebase)
    }

    var body: some View {
        Section {
            HStack(spacing: 12) {
                IconView(look.0, size: 34).foregroundStyle(look.1).symbolEffect(.rotate, options: .repeat(.continuous), isActive: look.0 == .progress).contentTransition(.symbolEffect(.replace))
                VStack(alignment: .leading, spacing: 2) {
                    Text(headline).font(.headline)
                    if let more { Text(more).font(.subheadline).foregroundStyle(.secondary) }
                }
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
            if let (place, car) = whole.car {
                NavigationLink(value: Place.train(ProjectID(path: review.path), branch: mr.targetBranch)) {
                    row(place == 1 ? T.trainFirst : T.trainAhead(count: place - 1), Ago.words(car.createdAt)) { IconView(.train, size: 24).foregroundStyle(Theme.run) }
                }
            } else if let waiting = whole.train?.count, waiting > 0 {
                NavigationLink(value: Place.train(ProjectID(path: review.path), branch: mr.targetBranch)) { row(T.trainOthers(count: waiting)) { IconView(.train, size: 24).foregroundStyle(.secondary) } }
            }
            if let p = mr.headPipeline ?? whole.pipelines.first {
                NavigationLink(value: Place.pipeline(ProjectID(path: review.path), p.id)) { row(T.mrPipeline, Status(p.status).word) { StatusMark(Status(p.status), size: 24) } }
            }
            if let a = whole.approvals, (a.approvalsRequired ?? 0) > 0 || a.approvedBy?.isEmpty == false {
                let left = a.approvalsLeft ?? 0
                HStack {
                    row(left == 0 ? T.mrApproved : T.mrApprovalsLeft(count: left)) { IconView(left == 0 ? .approved : .circleDashed, size: 24).foregroundStyle(left == 0 ? AnyShapeStyle(Theme.ok) : AnyShapeStyle(.tertiary)) }
                    Faces((a.approvedBy ?? []).map(\.user), size: 26)
                }
                .accessibilityElement(children: .combine)
            }
            if let rules = review.owners.value ?? nil, !rules.isEmpty, mr.state == "opened" {
                let left = rules.filter { !$0.optional && !$0.isDone }.reduce(0) { $0 + max(1, $1.approvals - $1.given.count) }
                NavigationLink(value: Place.mergeRequestPart(review.project, review.iid, .owners)) { row(T.ownersTitle, left == 0 ? T.ownersDone : T.ownersLeft(count: left)) { IconView(.shieldLock, size: 24).foregroundStyle(left == 0 ? Theme.ok : Theme.warn) } }
            }
            if review.talk.open > 0 { row(T.mrOpenThreads(count: review.talk.open)) { IconView(.messageCircle, size: 24).foregroundStyle(Theme.warn) } }
            if let n = mr.divergedCommitsCount, n > 0 { row(T.mrBehind(count: n, branch: mr.targetBranch)) { IconView(.arrowDown, size: 24).foregroundStyle(.secondary) } }
            if let error = mr.mergeError, !error.isEmpty { Text(error).font(.subheadline).foregroundStyle(Theme.bad.ink) }
            if status == "conflict" || mr.hasConflicts == true, session.server.has(.readConflicts) {
                NavigationLink(value: Place.mergeRequestPart(review.project, review.iid, .conflicts)) { row(T.conflictsShow) { IconView(.conflict, size: 24).foregroundStyle(Theme.warn) } }
            }
            if hasButtons { buttons.listRowSeparator(.hidden).listRowInsets(.init(top: 4, leading: 16, bottom: 16, trailing: 16)) }
        }
        .animation(.snappy, value: status)
        .confirmationDialog(T.trainLeaveAsk, isPresented: $leaving, titleVisibility: .visible) { Button(T.trainLeave, role: .destructive) { go { await review.leaveTrain() } } } message: { Text(T.trainLeaveText) }
    }

    private var buttons: some View {
        VStack(spacing: 8) {
            if whole.car != nil {
                Button { leaving = true } label: { wide(T.trainLeave) }.softButton(.large, bad: true)
            } else if mr.mergeWhenPipelineSucceeds == true {
                Button { go { await review.cancelAutoMerge() } } label: { wide(T.mrCancelAuto) }.softButton(.large)
            } else if canMergeNow {
                Button(action: merge) { wide(whole.train != nil ? (running ? T.trainJoinLater : T.trainJoin) : running ? T.mrMergeLater : T.mrMerge) }.mainButton()
            } else if status == "draft_status" {
                Button { go { await review.setDraft(false) } } label: { wide(T.mrReady) }.softButton(.large)
            }
            if canRebase { Button { go { await review.rebase() } } label: { wide(T.mrRebase) }.softButton(.large) }
        }
        .disabled(busy)
    }

    private func go(_ work: @escaping () async -> Void) { busy = true; Task { await work(); busy = false } }
    private func wide(_ title: String) -> some View { Text(title).frame(maxWidth: .infinity) }

    private func row(_ title: String, _ value: String? = nil, @ViewBuilder _ mark: () -> some View) -> some View {
        HStack(spacing: 12) {
            mark().frame(width: 34)
            let words = type.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0)) : AnyLayout(HStackLayout(spacing: 12))
            words {
                Text(title)
                if !type.isAccessibilitySize { Spacer(minLength: 0) }
                if let value { Text(value).foregroundStyle(.secondary) }
            }
            if type.isAccessibilitySize || value == nil { Spacer(minLength: 0) }
        }
        .accessibilityElement(children: .combine)
    }

    private var look: (Icon, Color) {
        if whole.car != nil { return (.train, Theme.run) }
        if mr.mergeWhenPipelineSucceeds == true { return (.clock, Theme.run) }
        switch status {
        case "mergeable": return (.circleCheckFilled, Theme.ok)
        case "ci_still_running", "checking", "unchecked", "preparing", "approvals_syncing": return (.progress, Theme.run)
        case "conflict", "need_rebase", "ci_must_pass", "requested_changes", "broken_status": return (.alertTriangle, Theme.warn)
        default: return (.circleDashed, .secondary)
        }
    }

    private var headline: String {
        if mr.rebaseInProgress == true { return T.mrRebasing }
        if let (place, _) = whole.car { return T.trainPlace(n: String(place)) }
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
        if whole.car != nil { return T.trainInto(branch: mr.targetBranch) }
        return switch status {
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
    @Environment(Workspace.self) private var work
    var review: Review
    @State private var squash = false
    @State private var remove = true
    /// Goes in at once, before everybody who waits.
    @State private var passes = false
    @State private var busy = false

    private var rides: Bool { review.whole.value?.train != nil }
    private var later: Bool { (review.mr?.headPipeline ?? review.whole.value?.pipelines.first).map { Status($0.status).going } ?? false }

    var body: some View {
        NavigationStack {
            Grouped {
                if let mr = review.mr {
                    Section {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(mr.title).font(.headline)
                            Text("\(mr.sourceBranch) → \(mr.targetBranch)").font(Mono.footnote).foregroundStyle(.secondary)
                        }
                    } footer: { if later { Text(T.mrMergeLaterText) } }
                }
                Section {
                    Toggle(T.mrSquash, isOn: $squash)
                    // the queue takes the branch away by what its merge request says of it
                    if !rides || passes { Toggle(T.mrRemoveBranch, isOn: $remove) }
                }
                if rides, !later { Section { Toggle(T.trainPass, isOn: $passes.animation(.snappy)) } footer: { Text(passes ? T.trainPassText : T.trainText) } }
            }
            .screen(T.mrMerge)
            .toolbar { ToolbarItem(placement: .cancellationAction) { CloseButton() } }
            .safeAreaBar(edge: .bottom) {
                Button {
                    busy = true
                    Task {
                        if rides && !passes ? await review.board(squash: squash, later: later) : await review.merge(squash: squash, removeBranch: remove, later: later) { dismiss() }
                        busy = false
                    }
                } label: {
                    if busy { ProgressView().frame(maxWidth: .infinity) } else { Text(rides && !passes ? (later ? T.trainJoinLater : T.trainJoin) : later ? T.mrMergeLater : T.mrMerge).frame(maxWidth: .infinity) }
                }
                .mainButton().disabled(busy).padding(.horizontal, 20).padding(.bottom, 8)
            }
        }
        .presentationDetents([.medium, .large])
        .onAppear {
            func wanted(_ habit: Preferences.Habit, _ asked: Bool) -> Bool { habit == .asked ? asked : habit == .always }
            squash = wanted(work.preferences.squash, review.mr?.squash ?? false)
            remove = wanted(work.preferences.removesBranch, review.mr?.shouldRemoveSourceBranch ?? review.mr?.forceRemoveSourceBranch ?? true)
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
            Grouped {
                if review.written > 0 {
                    Part(T.mrDrafts(count: review.written)) {
                        ForEach(review.unsent) { UnsentView(letter: $0, place: review.place) }
                        ForEach(review.drafts) { d in
                            VStack(alignment: .leading, spacing: 4) {
                                if let p = d.position, let path = p.newPath { Text("\(path.split(separator: "/").last ?? ""):\(p.newLine ?? p.oldLine ?? 0)").font(Mono.footnote).foregroundStyle(.secondary) }
                                Text(d.note).font(.subheadline).lineLimit(3)
                            }
                            .swipeActions { Button(role: .destructive) { Task { await review.drop(d) } } label: { Label(T.commonDelete, .trash) } }
                        }
                    }
                }
                Part { TextField(T.mrLastWord, text: $words, axis: .vertical).lineLimit(3...8) }
                if review.approvals?.userCanApprove == true { Part { Toggle(T.mrAndApprove, isOn: $approve) } }
            }
            .screen(T.mrFinish)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { CloseButton() }
                ToolbarItem(placement: .confirmationAction) {
                    ConfirmButton(T.talkSend, busy: busy) { busy = true; Task { if await review.send(words, approve: approve) { dismiss() }; busy = false } }
                        .disabled(review.written == 0 && words.allSatisfy(\.isWhitespace) && !approve)
                }
            }
        }
    }
}
